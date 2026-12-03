import AemiTestKit
import Testing

@testable import SunsetCore

/// Non-ASCII text goes from the parser to the screen in runs (`VTParser.printScalarRun`, `Screen.putScalarRun`), written a row at a time; one scalar
/// at a time (`print`, `putScalar`) stays the reference. Any input, cut anywhere, must give the same events, and the same screen: every cell, the
/// cursor, a pending wrap, the cell a mark would join and the history.
@Suite("Non-ASCII text in runs agrees with one scalar at a time")
struct ScalarRunTests {
    private static let pieces: [String] = [
        "日本語", "é", "àéîõü", "😀🎉", "👍🏽", "👨‍👩‍👧", "🇫🇷🇩🇪", "❤\u{FE0F}", "e\u{0301}", "\u{0301}", "\u{200D}", "한국어",
        "\u{1100}\u{1161}\u{11A8}", "Ω≈ç√", "—…€", "\u{FFFD}", "ab", " ", "x", "\r", "\n", "\r\n", "\u{8}", "\t",
        "\u{1B}[H", "\u{1B}[1;6H", "\u{1B}[2;3H", "\u{1B}[31m", "\u{1B}[0m", "\u{1B}[44m", "\u{1B}[K", "\u{1B}[2X",
        "\u{1B}[3@", "\u{1B}[?7l", "\u{1B}[?7h", "\u{1B}[4h", "\u{1B}[4l", "\u{1B}[2;3r", "\u{1B}[r", "\u{1B}[3b",
        "\u{C2}", "\u{1B}"
    ]

    /// `pieces` joined at random, sometimes a byte changed, and the cuts that split it into reads.
    private static func input(_ random: inout SeededRNG) -> (bytes: [UInt8], cuts: [Int]) {
        var bytes: [UInt8] = []
        for _ in 0 ..< 1 + random.below(24) { bytes += Array(pieces[random.below(pieces.count)].utf8) }
        if random.below(5) == 0 { bytes[random.below(bytes.count)] = UInt8(0x80 + random.below(0x80)) }
        let cuts = (0 ..< random.below(5)).map { _ in random.below(bytes.count + 1) }.sorted()
        return (bytes, cuts)
    }

    private static func feed<Sink: VTSink>(_ bytes: [UInt8], cuts: [Int], runs: Bool, into sink: inout Sink) {
        var parser = VTParser()
        parser.scalarRunPath = runs
        var start = 0
        for cut in cuts + [bytes.count] where cut >= start {
            bytes[start ..< cut].withUnsafeBufferPointer { parser.parse($0.span, into: &sink) }
            start = cut
        }
    }

    /// What a later byte can see of a screen: its cells, its cursor and wrap, what a mark joins, and the lines it scrolled away.
    private static func state(_ screen: Screen) -> String {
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
        return """
            \(cells.map(\.raw)) \(history.map(\.raw)) wrapped \(wrapped) used \(used)
            cursor \(screen.row),\(screen.column) pending \(screen.pendingWrap) head \(screen.lastHead) \
            joinable \(screen.joinable) joiner \(screen.afterJoiner) last \(screen.lastPrinted)
            """
    }

    @Test("random input, cut anywhere, gives the same events in runs and one at a time")
    func sameEvents() {
        var random = SeededRNG(seed: 0x5CA1_A2)
        for round in 0 ..< 2000 {
            let (bytes, cuts) = Self.input(&random)
            var single = Recorder()
            var runs = Recorder()
            Self.feed(bytes, cuts: cuts, runs: false, into: &single)
            Self.feed(bytes, cuts: cuts, runs: true, into: &runs)
            guard single.events == runs.events else {
                Issue.record("round \(round): \(bytes) cut at \(cuts)")
                return
            }
        }
    }

    @Test("random input, cut anywhere, leaves the same screen in runs and one at a time")
    func sameScreen() {
        var random = SeededRNG(seed: 0x5CA1_A3)
        for round in 0 ..< 4000 {
            let (bytes, cuts) = Self.input(&random)
            var single = Screen(columns: 7, rows: 4, scrollbackLimit: 50)
            var runs = Screen(columns: 7, rows: 4, scrollbackLimit: 50)
            Self.feed(bytes, cuts: cuts, runs: false, into: &single)
            Self.feed(bytes, cuts: cuts, runs: true, into: &runs)
            let expected = Self.state(single)
            let found = Self.state(runs)
            guard expected == found else {
                let text = String(decoding: bytes, as: UTF8.self).debugDescription
                Issue.record("round \(round): \(text)\n\(expected)\n\(found)")
                return
            }
        }
    }

    @Test("a run over a row of wide characters cuts them where it starts and ends, as one at a time does")
    func overwritesWideCharacters() {
        for start in 1 ... 6 {
            for text in ["é", "éè", "日", "éà日", "日本"] {
                let bytes = Array("日本語中文\u{1B}[1;\(start)H\(text)".utf8)
                var single = Screen(columns: 12, rows: 2)
                var runs = Screen(columns: 12, rows: 2)
                Self.feed(bytes, cuts: [], runs: false, into: &single)
                Self.feed(bytes, cuts: [], runs: true, into: &runs)
                #expect(Self.state(single) == Self.state(runs), "at column \(start): \(text)")
            }
        }
    }
}
