import AemiTestKit

@testable import SunsetCore

/// What the tests of the parser's runs (`ScalarRunTests`, `LineRunTests`) share: random input cut into reads, fed through a parser set one way or the
/// other, and what a later byte can see of the screen it leaves.
enum RunComparison {
    /// `pieces` joined at random, sometimes a byte changed, and the cuts that split it into reads.
    static func input(_ pieces: [String], _ random: inout SeededRNG) -> (bytes: [UInt8], cuts: [Int]) {
        var bytes: [UInt8] = []
        for _ in 0 ..< 1 + random.below(24) { bytes += Array(pieces[random.below(pieces.count)].utf8) }
        if random.below(5) == 0 { bytes[random.below(bytes.count)] = UInt8(0x80 + random.below(0x80)) }
        let cuts = (0 ..< random.below(5)).map { _ in random.below(bytes.count + 1) }.sorted()
        return (bytes, cuts)
    }

    /// `bytes`, in the reads `cuts` makes, through a parser that `configure` sets.
    static func feed<Sink: VTSink>(
        _ bytes: [UInt8],
        cuts: [Int],
        into sink: inout Sink,
        configure: (inout VTParser) -> Void
    ) {
        var parser = VTParser()
        configure(&parser)
        var start = 0
        for cut in cuts + [bytes.count] where cut >= start {
            bytes[start ..< cut].withUnsafeBufferPointer { parser.parse($0.span, into: &sink) }
            start = cut
        }
    }

    /// What a later byte can see of a screen: its cells, its cursor and wrap, what a mark joins, the lines it scrolled away, and which rows a
    /// renderer must draw again.
    static func state(_ screen: Screen) -> String {
        var cells: [Cell] = []
        for row in 0 ..< screen.rows {
            for column in 0 ..< screen.columns { cells.append(screen.cell(row: row, column: column)) }
        }
        var history: [Cell] = []
        for line in 0 ..< screen.scrollback.count {
            for column in 0 ..< screen.columns { history.append(screen.scrollback[line, column]) }
        }
        let wrapped = (0 ..< screen.rows).map { screen.grid.isWrapped(row: $0) }
        let used = (0 ..< screen.rows).map { screen.grid.usedCount(row: $0) }
        let moved = (0 ..< screen.rows).map { screen.movedFrom(row: $0) }
        return """
            \(cells.map(\.raw)) \(history.map(\.raw)) wrapped \(wrapped) used \(used) moved \(moved)
            cursor \(screen.row),\(screen.column) pending \(screen.pendingWrap) head \(screen.lastHead) \
            joinable \(screen.joinable) joiner \(screen.afterJoiner) last \(screen.lastPrinted)
            """
    }
}
