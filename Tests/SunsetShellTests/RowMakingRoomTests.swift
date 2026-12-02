import Foundation
import SunsetPane
import Testing

@testable import SunsetShellModel

/// The rows on each side of where a dragged tab would go move apart; nothing else moves.
@Suite("Rows making room")
struct RowMakingRoomTests {
    private let rows = (0 ..< 4).map { _ in Workspace.ItemID() }

    private func offsets(owner: Int, _ action: TabDropAction) -> [CGFloat] {
        rows.map { RowMakingRoom.offset(of: $0, rows: rows, owner: rows[owner], action: action, room: 20) }
    }

    @Test func `before a row: the one above moves up, it moves down`() {
        #expect(offsets(owner: 2, .moveBefore) == [0, -10, 10, 0])
    }

    @Test func `after a row: it moves up, the one below moves down`() {
        #expect(offsets(owner: 1, .moveAfter) == [0, -10, 10, 0])
    }

    /// t450: a gap kept by its place stayed after a drop moved the rows above it, and two rows stayed apart, each over its
    /// neighbour. Named by the row under it, it opens before that row wherever the row now is, and not at all once the
    /// row has gone.
    @Test func `a gap is named by the row under it: it follows the row and goes with it`() {
        func offsets(_ list: [Workspace.ItemID], gap: Workspace.ItemID) -> [CGFloat] {
            list.map { RowMakingRoom.offset(of: $0, rows: list, gap: gap, drop: nil, room: 20) }
        }
        #expect(offsets(rows, gap: rows[2]) == [0, -10, 10, 0])
        // The first row moved to the end: the gap's row is now second.
        #expect(offsets([rows[1], rows[2], rows[3], rows[0]], gap: rows[2]) == [-10, 10, 0, 0])
        #expect(offsets([rows[0], rows[1], rows[3]], gap: rows[2]) == [0, 0, 0], "its row gone, nothing moves")
    }

    @Test func `at the ends only the row there moves; a split moves nothing`() {
        #expect(offsets(owner: 0, .moveBefore) == [10, 0, 0, 0])
        #expect(offsets(owner: 3, .moveAfter) == [0, 0, 0, -10])
        #expect(offsets(owner: 1, .split(.left)) == [0, 0, 0, 0])
    }
}
