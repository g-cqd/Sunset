#if canImport(Darwin)
    internal import Darwin
#elseif canImport(Glibc)
    internal import Glibc
#elseif canImport(Musl)
    internal import Musl
#endif

/// The cells of one history chunk, in memory it owns and gives back to the system when the last copy of the history that holds it lets go.
///
/// An array's memory goes back to malloc, which keeps the pages counted against the process: on macOS 27.2, 48 MB freed in blocks of 16 KiB to 32 MiB
/// stayed in the footprint, and `malloc_zone_pressure_relief` returned none of it. A flood's history held its peak after it was packed, cleared or its
/// tab closed (100 000 lines of 120 columns: 103 MB, all three). Advising the pages before freeing them is no way out: malloc hands them out again still
/// marked reusable (every page, measured), so the kernel may take back what their next owner wrote.
///
/// So a store of more than a page is a mapping of its own, unmapped when it goes; a smaller one (a chunk of short lines) comes from malloc, where a page
/// each would cost more than it gives back. It is written only while one copy of the history holds it (`Scrollback.Chunk` copies it first otherwise), as
/// an array's storage is: which is what makes sending it across tasks safe.
final class HistoryCells: @unchecked Sendable {
    let capacity: Int
    private(set) var count = 0
    private let base: UnsafeMutablePointer<Cell>
    /// The bytes mapped for it; 0 when it came from malloc.
    private let mapped: Int

    static let pageBytes = Int(getpagesize())
    /// The most cells a store from malloc holds: past a page, it is mapped.
    static let pageCells = pageBytes / MemoryLayout<Cell>.stride

    /// Room for at least `capacity` cells, none held yet.
    init(capacity: Int) {
        let bytes = capacity * MemoryLayout<Cell>.stride
        if capacity > Self.pageCells, let mapping = Self.map(bytes) {
            let rounded = (bytes + Self.pageBytes - 1) / Self.pageBytes * Self.pageBytes
            base = unsafe mapping.bindMemory(to: Cell.self, capacity: rounded / MemoryLayout<Cell>.stride)
            self.capacity = rounded / MemoryLayout<Cell>.stride
            mapped = rounded
        } else {
            base = UnsafeMutablePointer<Cell>.allocate(capacity: max(1, capacity))
            self.capacity = max(1, capacity)
            mapped = 0
        }
    }

    /// The same cells, in a store with room for `capacity` (at least as many as it holds).
    convenience init(copying other: HistoryCells, capacity: Int) {
        self.init(capacity: max(capacity, other.count))
        unsafe base.update(from: other.base, count: other.count)
        count = other.count
    }

    deinit {
        if mapped > 0 {
            unsafe munmap(UnsafeMutableRawPointer(base), mapped)
        } else {
            unsafe base.deallocate()
        }
    }

    /// Whether it is a mapping of its own (more than a page), given back whole when it goes.
    var isMapped: Bool {
        mapped > 0
    }

    subscript(index: Int) -> Cell {
        get {
            precondition(index >= 0 && index < count, "a history cell inside its chunk")
            return unsafe base[index]
        }
        set {
            precondition(index >= 0 && index < count, "a history cell inside its chunk")
            unsafe base[index] = newValue
        }
    }

    /// `body` with the cells from `start` up to `end`, valid for the call only (the store is held for it).
    func withCells<Result>(from start: Int, to end: Int, _ body: (UnsafeBufferPointer<Cell>) -> Result) -> Result {
        precondition(start >= 0 && start <= end && end <= count, "a range of a history chunk")
        return withExtendedLifetime(self) { unsafe body(UnsafeBufferPointer(start: base + start, count: end - start)) }
    }

    /// `body` with the bytes of every cell held (what packing reads).
    func withBytes<Result>(_ body: (UnsafeRawBufferPointer) -> Result) -> Result {
        withExtendedLifetime(self) {
            unsafe body(UnsafeRawBufferPointer(start: base, count: count * MemoryLayout<Cell>.stride))
        }
    }

    /// Fills the store from bytes written by `body` into room for `count` cells (what unpacking writes). Returns what `body` did.
    func fill(count: Int, _ body: (UnsafeMutableRawBufferPointer) -> Bool) -> Bool {
        precondition(count <= capacity, "room for the cells")
        let done = unsafe body(UnsafeMutableRawBufferPointer(start: base, count: count * MemoryLayout<Cell>.stride))
        self.count = done ? count : 0
        return done
    }

    /// Writes `cells` after the ones held. The caller made sure there is room and that no other copy holds the store.
    /// - Returns: how many cells it holds now.
    @discardableResult @inline(__always) func append(_ cells: UnsafeBufferPointer<Cell>) -> Int {
        precondition(count + cells.count <= capacity, "room for the line")
        // A short line is copied cell by cell: a `memmove` call costs more than the copy for a few cells.
        if cells.count <= 8 {
            for index in 0 ..< cells.count { unsafe (base + count + index).initialize(to: cells[index]) }
        } else if let source = cells.baseAddress {
            unsafe (base + count).update(from: source, count: cells.count)
        }
        count += cells.count
        return count
    }

    /// Holds no cells again, keeping its room (the spare chunk's store is written again).
    func removeAll() {
        count = 0
    }

    private static func map(_ bytes: Int) -> UnsafeMutableRawPointer? {
        #if canImport(Darwin)
            let flags = MAP_PRIVATE | MAP_ANON
        #else
            let flags = MAP_PRIVATE | MAP_ANONYMOUS
        #endif
        let mapping = unsafe mmap(nil, bytes, PROT_READ | PROT_WRITE, flags, -1, 0)
        guard let mapping = unsafe mapping, unsafe mapping != MAP_FAILED else { return nil }
        return unsafe mapping
    }
}
