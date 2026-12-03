internal import Synchronization

/// The cells of one history chunk in packed form. It is a class so that every copy of the history (a snapshot for the renderer) shares the packed bytes and the
/// decoded cells: a line is decoded once, on the first read, and the decoded cells stay until `releaseDecoded()` (idle again), so that scrolling through the
/// history does not decode a chunk for every line. Reading from several tasks at once is safe.
final class PackedCells: Sendable {
    let bytes: [UInt8]
    let count: Int
    private let codec: any HistoryCodec
    /// In memory given back to the system once released and read by no one (`HistoryCells`): scrolling through a packed history decodes all of it.
    private let decoded = Mutex<HistoryCells?>(nil)

    init(bytes: [UInt8], count: Int, codec: any HistoryCodec) {
        self.bytes = bytes
        self.count = count
        self.codec = codec
    }

    func cell(at index: Int) -> Cell {
        decoded.withLock { cache in
            if cache == nil { cache = decode() }
            return cache.map { $0[index] } ?? .empty
        }
    }

    /// All the cells (decoded, and kept): shared with the cache, so read only.
    func cells() -> HistoryCells? {
        decoded.withLock { cache in
            if cache == nil { cache = decode() }
            return cache
        }
    }

    func releaseDecoded() {
        decoded.withLock { $0 = nil }
    }

    /// Blank cells when the codec cannot unpack: a damaged line is a blank line, not a crash.
    private func decode() -> HistoryCells {
        let cells = HistoryCells(capacity: count)
        if !cells.fill(count: count, { unsafe codec.unpack(bytes, into: $0) }) {
            _ = cells.fill(count: count) { bytes in
                bytes.initializeMemory(as: UInt8.self, repeating: 0)
                return true
            }
        }
        return cells
    }
}
