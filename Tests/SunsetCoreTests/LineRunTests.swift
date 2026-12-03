import AemiTestKit
import Testing

@testable import SunsetCore

/// Lines of text (printable ASCII with CR and LF) go from the parser to the screen in one call (`VTSink.printLines`) and are written on its buffers
/// held for the run (`LineRun`); one run or control at a time stays the reference. Any input, cut anywhere, must give the same events, and the
/// same screen: cells, history, cursor, wrap, and the rows a renderer must draw again.
@Suite("Lines of text in one run agree with one run or control at a time")
struct LineRunTests {
    private static let pieces: [String] = [
        "y\r\n", "\r\n", "\n", "\r", "abc", "hello world", "x", "  ", "\n\n\n", "a\rb\nc", "1234567", "12345678",
        "日本", "é", "\u{8}", "\t", "\u{7}", "\u{1B}[H", "\u{1B}[3;5H", "\u{1B}[4;1H", "\u{1B}[2;3r", "\u{1B}[1;2r",
        "\u{1B}[3;4r", "\u{1B}[r", "\u{1B}[31m", "\u{1B}[44m", "\u{1B}[0m", "\u{1B}[K", "\u{1B}[2J", "\u{1B}[?7l",
        "\u{1B}[?7h", "\u{1B}[4h", "\u{1B}[4l", "\u{1B}[20h", "\u{1B}[20l", "\u{1B}[?1049h", "\u{1B}[?1049l",
        "\u{1B}(0", "\u{1B}(B", "\u{1B}M", "\u{1B}D", "\u{1B}[2S", "\u{1B}[L", "\u{1B}"
    ]

    private static func feed<Sink: VTSink>(_ bytes: [UInt8], cuts: [Int], runs: Bool, into sink: inout Sink) {
        RunComparison.feed(bytes, cuts: cuts, into: &sink) { $0.lineRunPath = runs }
    }

    @Test("random input, cut anywhere, gives the same events in one run and one at a time")
    func sameEvents() {
        var random = SeededRNG(seed: 0x11E5_01)
        for round in 0 ..< 2000 {
            let (bytes, cuts) = RunComparison.input(Self.pieces, &random)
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

    @Test("random input, cut anywhere, leaves the same screen in one run and one at a time")
    func sameScreen() {
        var random = SeededRNG(seed: 0x11E5_02)
        for round in 0 ..< 4000 {
            let (bytes, cuts) = RunComparison.input(Self.pieces, &random)
            let limit = random.below(3) == 0 ? 0 : 5
            var single = Screen(columns: 7, rows: 4, scrollbackLimit: limit)
            var runs = Screen(columns: 7, rows: 4, scrollbackLimit: limit)
            single.clearDirty()
            runs.clearDirty()
            Self.feed(bytes, cuts: cuts, runs: false, into: &single)
            Self.feed(bytes, cuts: cuts, runs: true, into: &runs)
            let expected = RunComparison.state(single)
            let found = RunComparison.state(runs)
            guard expected == found else {
                let text = String(decoding: bytes, as: UTF8.self).debugDescription
                Issue.record("round \(round): \(text)\n\(expected)\n\(found)")
                return
            }
        }
    }

    @Test("a flood of short lines past the history's limit keeps the newest lines, as one at a time does")
    func floodPastTheLimit() {
        let bytes = Array(String(repeating: "line\r\n", count: 400).utf8) + Array("last".utf8)
        var single = Screen(columns: 10, rows: 5, scrollbackLimit: 300)
        var runs = Screen(columns: 10, rows: 5, scrollbackLimit: 300)
        Self.feed(bytes, cuts: [], runs: false, into: &single)
        Self.feed(bytes, cuts: [], runs: true, into: &runs)
        #expect(RunComparison.state(single) == RunComparison.state(runs))
        #expect(runs.scrollback.count == 300)
        #expect(runs.text(row: 4).hasPrefix("last"))
    }
}
