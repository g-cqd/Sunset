/// Lines that left the top of the primary screen, oldest first, at most `limit` of them, `columns` cells each.
///
/// The lines live in chunks of `chunkLines`. A copy of the history (a snapshot of the screen for the renderer) shares every chunk with the original, and
/// writing to the original copies only the newest chunk, never the whole history: with one flat array every snapshot made the next line copy up to
/// 100 000 lines (measured: 42 times the instructions of a flood without snapshots). The oldest chunk is released as soon as all of its lines are gone, so
/// the memory held is at most `limit` plus one chunk.
struct Scrollback: Sendable {
    static let chunkLines = 128

    /// A line is kept without its trailing blank cells (see `push`): `ends[i]` is where line `i` ends in `cells` (it starts where line `i - 1` ended), and
    /// the top bit says that the line continues on the next (it wrapped): one array to append to per line instead of two.
    struct Chunk: Sendable {
        /// The cells, in memory given back to the system when no copy holds them any more (`HistoryCells`); none when the chunk is empty or packed.
        var cells: HistoryCells?
        var ends = ContiguousArray<UInt32>()
        /// The cells in packed form (`cells` is then none): see `Scrollback+Packing`.
        var packed: PackedCells?

        var cellCount: Int {
            cells?.count ?? 0
        }

        func cell(at index: Int) -> Cell {
            if let packed { return packed.cell(at: index) }
            guard let cells else { preconditionFailure("a history cell inside its chunk") }
            return cells[index]
        }

        /// Adds a line: its cells (without the trailing blanks) and where it ends. `room`: the most cells the chunk can hold (its lines, as wide as the
        /// screen), what a store past a page is mapped for at once.
        @inline(__always) mutating func append(_ line: UnsafeBufferPointer<Cell>, wrapped: Bool, room: Int) {
            var end = cellCount
            // An empty line writes no cell: only where it ends (no store to own, nor to make for a chunk of empty lines).
            if !line.isEmpty {
                if !isKnownUniquelyReferenced(&cells) || end + line.count > cells.unsafelyUnwrapped.capacity {
                    reserve(end + line.count, room: room)
                }
                end = cells.unsafelyUnwrapped.append(line)
            }
            ends.append(UInt32(end) | (wrapped ? Scrollback.wrappedBit : 0))
        }

        /// A store of its own (another copy of the history holds the one it had) with room for `needed` cells: twice the room while it fits in a page,
        /// then all of `room` at once (mapped: only the pages written are counted, and it never moves again).
        @inline(never) mutating func reserve(_ needed: Int, room: Int) {
            let held = cells?.capacity ?? 0
            let capacity =
                needed <= HistoryCells.pageCells
                ? min(HistoryCells.pageCells, max(needed, 64, held * 2))
                : max(needed, room)
            cells = cells.map { HistoryCells(copying: $0, capacity: capacity) } ?? HistoryCells(capacity: capacity)
        }

        /// The store, held by this copy alone (copied first when another copy holds it): before its cells are rewritten.
        mutating func ownCells() -> HistoryCells? {
            if !isKnownUniquelyReferenced(&cells), let shared = cells {
                cells = HistoryCells(copying: shared, capacity: shared.capacity)
            }
            return cells
        }
    }

    static let wrappedBit: UInt32 = 1 << 31

    let columns: Int
    let limit: Int
    var chunks: [Chunk] = []
    /// The chunk released last, emptied and kept for the next one: a history that is full and rolling allocates nothing.
    private var spare: Chunk?
    /// Lines gone from the front of `chunks`: the chunks wholly gone stay in place, emptied, until `deadChunksLimit` of them are removed at once (removing
    /// the first element shifts the whole array: once every 128 lines it was 4 % of a scrolling flood with a full history).
    private var head = 0
    private static let deadChunksLimit = 64
    private(set) var count = 0
    /// How many lines have left the history so far (dropped when it was full, or cleared): with a line's index it makes a number that does not change while
    /// the history rolls (`PromptMark`).
    var evicted = 0

    init(columns: Int, limit: Int) {
        self.columns = columns
        self.limit = max(0, limit)
    }

    /// Cells held in memory: a line is kept without its trailing blank cells.
    var storedCells: Int {
        chunks.reduce(0) { $0 + $1.cellCount }
    }

    /// Lines held in memory, the ones past the limit that are not yet released included.
    var storedLines: Int {
        chunks.reduce(0) { $0 + $1.ends.count }
    }

    subscript(line: Int, column: Int) -> Cell {
        let (chunk, start, end) = bounds(of: line)
        return column < end - start ? chunks[chunk].cell(at: start + column) : .empty
    }

    /// `body` with the cells of `line`, without its trailing blank cells (it is kept without them): one lookup for the line, not one a cell. The
    /// cells are valid for the call only: what keeps them outside it is a copy.
    func withCells<Result>(line: Int, _ body: (UnsafeBufferPointer<Cell>) -> Result) -> Result {
        let (chunk, start, end) = bounds(of: line)
        guard let store = chunks[chunk].packed?.cells() ?? chunks[chunk].cells else {
            return unsafe body(UnsafeBufferPointer(start: nil, count: 0))
        }
        return store.withCells(from: start, to: end, body)
    }

    func isWrapped(_ line: Int) -> Bool {
        let (chunk, index) = locate(line)
        return chunks[chunk].ends[index] & Self.wrappedBit != 0
    }

    /// The chunk that holds `line`, and where its cells start and end in it.
    private func bounds(of line: Int) -> (chunk: Int, start: Int, end: Int) {
        let (chunk, index) = locate(line)
        let start = index == 0 ? 0 : Int(chunks[chunk].ends[index - 1] & ~Self.wrappedBit)
        return (chunk, start, Int(chunks[chunk].ends[index] & ~Self.wrappedBit))
    }

    func locate(_ line: Int) -> (chunk: Int, index: Int) {
        let absolute = head + line
        return (absolute / Self.chunkLines, absolute % Self.chunkLines)
    }

    /// Whether the chunk that holds `line` is stored in memory shared with a chunk of `other` (a copy not written to since): a copy must not pay for the lines.
    func sharesStorage(line: Int, with other: Scrollback) -> Bool {
        let (chunk, _) = locate(line)
        let address = chunks[chunk].ends.withUnsafeBufferPointer { $0.baseAddress }
        return other.chunks.contains { $0.ends.withUnsafeBufferPointer { $0.baseAddress } == address }
    }

    /// Adds a line at the newest end, dropping the oldest when full. `line` may stop short of `columns`: the cells after it are empty.
    mutating func push(_ line: ArraySlice<Cell>, wrapped isWrapped: Bool) {
        line.withUnsafeBufferPointer { push(cells: $0, wrapped: isWrapped) }
    }

    /// The same from the cells where they are (a scroll saves a row of the screen without making a slice of it).
    @inline(__always) mutating func push(cells line: UnsafeBufferPointer<Cell>, wrapped isWrapped: Bool) {
        guard limit > 0 else {
            evicted += 1
            return
        }
        precondition(line.count <= columns, "a scrollback line is no wider than the screen was")
        if count == limit {
            // The line that goes; the chunk it leaves empty, once in `chunkLines`, is released out of line.
            head += 1
            count -= 1
            evicted += 1
            if head % Self.chunkLines == 0 { releaseOldestChunk() }
        }
        var newest = chunks.count - 1
        if newest < 0 || chunks[newest].ends.count == Self.chunkLines {
            var fresh = spare ?? Chunk()
            spare = nil
            fresh.ends.reserveCapacity(Self.chunkLines)
            chunks.append(fresh)
            newest = chunks.count - 1
        }
        // Only the cells up to the last one that is not blank: a line of text is mostly a few cells and then blanks, and the blanks are implied.
        // A short line is looked at here: calling the kernel costs more than the few cells it would scan.
        var used = line.count
        if used > 16 {
            used = CellKernels.usedLength(line)
        } else {
            while used > 0, line[used - 1].raw == 0 { used -= 1 }
        }
        chunks[newest]
            .append(
                UnsafeBufferPointer(rebasing: line[0 ..< used]),
                wrapped: isWrapped,
                room: Self.chunkLines * columns
            )
        count += 1
    }

    @inline(never) private mutating func releaseOldestChunk() {
        // The chunk that just emptied is kept as the spare (its storage is used again) and an empty one takes its place.
        let dead = head / Self.chunkLines - 1
        var released = Chunk()
        swap(&released, &chunks[dead])
        if released.packed != nil {
            released.packed = nil
            released.cells = nil
        }
        // Its store is written again only if no other copy holds it (a snapshot that still shows those lines): else it goes with that copy.
        if isKnownUniquelyReferenced(&released.cells) {
            released.cells?.removeAll()
        } else {
            released.cells = nil
        }
        released.ends.removeAll(keepingCapacity: true)
        spare = released
        if dead + 1 >= Self.deadChunksLimit {
            chunks.removeFirst(dead + 1)
            head -= (dead + 1) * Self.chunkLines
        }
    }

    mutating func removeAll() {
        evicted += count
        chunks.removeAll()
        spare = nil
        head = 0
        count = 0
    }

    /// Rewrites every cell's style id, newest line first (style table compaction: when the table cannot hold every style, the oldest lines are the ones
    /// that lose theirs).
    mutating func mapStyles(_ map: (UInt16) -> UInt16) {
        var chunk = chunks.count - 1
        while chunk >= 0 {
            unpack(chunk)
            if let cells = chunks[chunk].ownCells() {
                var index = cells.count - 1
                while index >= 0 {
                    let cell = cells[index]
                    cells[index] = cell.withStyle(map(cell.styleID))
                    index -= 1
                }
            }
            chunk -= 1
        }
    }
}
