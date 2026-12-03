import AemiTestKit
import Testing

@testable import SunsetCore

/// The history's cells live in memory each chunk owns (`HistoryCells`) and that goes back to the system when the last copy holding it lets go: the copies
/// (the renderer's snapshots, the owner's older screen), the packed form and the readers must never see it go while they read it, nor see another copy's
/// writes.
@Suite("History cells: owned memory, let go by the last copy that holds it")
struct HistoryCellsTests {
    private static func line(_ value: UInt32, _ width: Int, style: UInt16 = 0) -> [Cell] {
        (0 ..< width).map { Cell(scalar: value + UInt32($0 % 3), width: .narrow, style: style) }
    }

    /// `uniform`: every cell of a line the same, which the test codec packs (it packs runs of equal cells, and gives up on anything else).
    private static func filled(lines: Int, columns: Int, width: Int? = nil, uniform: Bool = false) -> Scrollback {
        var history = Scrollback(columns: columns, limit: 10_000)
        for index in 0 ..< lines {
            let cells =
                uniform
                ? Array(
                    repeating: Cell(scalar: UInt32(65 + index % 26), width: .narrow, style: 0),
                    count: width ?? columns
                )
                : line(UInt32(65 + index % 26), width ?? columns)
            history.push(ArraySlice(cells), wrapped: index % 5 == 0)
        }
        return history
    }

    private static func text(_ history: Scrollback, line: Int) -> [UInt32] {
        history.withCells(line: line) { $0.map(\.scalar) }
    }

    @Test func `a chunk of long lines is a mapping of its own; one of short lines comes from malloc`() {
        let long = Self.filled(lines: Scrollback.chunkLines, columns: 120)
        let short = Self.filled(lines: Scrollback.chunkLines, columns: 120, width: 2)
        #expect(long.chunks[0].cells?.isMapped == true)
        #expect(short.chunks[0].cells?.isMapped == false)
        #expect(Self.text(long, line: 127).count == 120 && Self.text(short, line: 127).count == 2)
    }

    @Test func `cleared, the history keeps its cells for as long as a copy holds them, and lets go of them after`() {
        var history = Self.filled(lines: 300, columns: 120)
        weak let store = history.chunks[0].cells
        var copy: Scrollback? = history
        history.removeAll()
        #expect(store != nil, "the copy still holds the first chunk")
        #expect(copy.map { Self.text($0, line: 0) } == Self.line(65, 120).map(\.scalar))
        #expect(copy.map { Self.text($0, line: 299) } == Self.line(UInt32(65 + 299 % 26), 120).map(\.scalar))
        copy = nil
        #expect(store == nil, "no copy holds it: it went back")
    }

    @Test func `packed, a chunk's cells stay for the older copy until it takes the packed history`() {
        var history = Self.filled(lines: 1000, columns: 120, uniform: true)
        weak let store = history.chunks[0].cells
        var older = history
        #expect(history.pack(using: WordRunCodec(), keepingRecent: 1) > 0)
        #expect(history.chunks[0].cells == nil && history.chunks[0].packed != nil)
        #expect(store != nil, "the older copy still holds it")
        for line in [0, 127, 128, 500, 999] {
            #expect(Self.text(older, line: line) == Self.text(history, line: line), "line \(line)")
        }
        older = history
        #expect(store == nil, "taken the packed history: the cells went back")
        #expect(Self.text(older, line: 5) == Array(repeating: UInt32(65 + 5), count: 120))
    }

    @Test func `cells decoded from a packed chunk go once released, and a reader holding them keeps them`() {
        var history = Self.filled(lines: 600, columns: 120, uniform: true)
        history.pack(using: WordRunCodec(), keepingRecent: 1)
        weak let decoded = history.chunks[0].packed?.cells()
        #expect(decoded != nil)
        history.releaseDecoded()
        #expect(decoded == nil, "released and read by no one")
        let held = history.chunks[0].packed?.cells()
        history.releaseDecoded()
        #expect(held?.count == 128 * 120, "a reader's cells outlive the release")
        #expect(held.map { $0[0].scalar } == 65)
    }

    @Test func `a row of the history read through the screen is a copy that outlives the screen`() {
        var terminal: Terminal? = Terminal(columns: 120, rows: 4, scrollbackLimit: 1000)
        for index in 0 ..< 600 { terminal?.feed(String(repeating: "x", count: index % 120 + 1) + "\r\n") }
        let back = terminal?.screen.scrollbackCount ?? 0
        let row = terminal?.screen.viewportRow(0, scrolledBack: back)
        terminal = nil
        #expect(row?.count == 1 && row?.first?.scalar == 0x78, "the oldest line: one x, read after the screen went")
    }

    @Test func `rewriting the styles of a chunk a copy shares leaves the copy as it was`() {
        var history = Self.filled(lines: 300, columns: 40)
        let copy = history
        history.mapStyles { $0 + 7 }
        #expect(history[0, 0].styleID == 7)
        #expect(copy[0, 0].styleID == 0, "the copy's cells are its own")
    }

    /// One copy of the history and what it must hold: its lines, newest last.
    private struct Model {
        var lines: [[Cell]] = []
        var wrapped: [Bool] = []
    }

    @Test func `random pushes, copies, packing, style rewrites and clears: every copy reads what it holds`() {
        var random = SeededRNG(seed: 0x4157_0001)
        for round in 0 ..< 30 {
            let columns = [3, 40, 130][random.below(3)]
            let limit = [50, 300, 2000][random.below(3)]
            var history = Scrollback(columns: columns, limit: limit)
            var model = Model()
            var copies: [(Scrollback, Model)] = []
            for step in 0 ..< 300 {
                switch random.below(20) {
                    case 0:
                        copies.append((history, model))
                        if copies.count > 3 { copies.removeFirst() }
                    case 1:
                        history.pack(using: WordRunCodec(), keepingRecent: random.below(3), limit: 1 + random.below(4))
                    case 2:
                        history.releaseDecoded()
                    case 3:
                        let shift = UInt16(1 + random.below(5))
                        history.mapStyles { $0 &+ shift }
                        model.lines = model.lines.map { $0.map { $0.withStyle($0.styleID &+ shift) } }
                    case 4 where random.below(10) == 0:
                        history.removeAll()
                        model = Model()
                    case 5 where !copies.isEmpty:
                        // Go on writing to a copy: copies that both write must not see each other's lines.
                        let other = random.below(copies.count)
                        swap(&history, &copies[other].0)
                        swap(&model, &copies[other].1)
                    default:
                        Self.push(1 + random.below(40), into: &history, &model, columns: columns, limit: limit, &random)
                }
                for (held, expected) in [(history, model)] + copies {
                    if let difference = Self.difference(held, expected, &random) {
                        Issue.record("round \(round) step \(step) (columns \(columns), limit \(limit)): \(difference)")
                        return
                    }
                }
            }
        }
    }

    /// `count` random lines pushed to the history and to its model.
    private static func push(
        _ count: Int,
        into history: inout Scrollback,
        _ model: inout Model,
        columns: Int,
        limit: Int,
        _ random: inout SeededRNG
    ) {
        for _ in 0 ..< count {
            let width = random.below(3) == 0 ? columns : random.below(columns + 1)
            let cells = line(UInt32(65 + random.below(26)), width, style: UInt16(random.below(4)))
            let wraps = random.below(4) == 0
            history.push(ArraySlice(cells), wrapped: wraps)
            model.lines.append(cells)
            model.wrapped.append(wraps)
            if model.lines.count > limit {
                model.lines.removeFirst()
                model.wrapped.removeFirst()
            }
        }
    }

    /// What differs between a copy of the history and its model, at a few random lines: nothing, or what.
    private static func difference(_ held: Scrollback, _ expected: Model, _ random: inout SeededRNG) -> String? {
        guard held.count == expected.lines.count else { return "\(held.count) lines, \(expected.lines.count) expected" }
        for _ in 0 ..< 4 where held.count > 0 {
            let line = random.below(held.count)
            let found = held.withCells(line: line) { Array($0) }
            if found != expected.lines[line] || held.isWrapped(line) != expected.wrapped[line] {
                return "line \(line) of \(held.count) differs"
            }
        }
        return nil
    }
}
