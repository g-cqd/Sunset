import Foundation
import SunsetPane
import Testing

@testable import SunsetShellModel

/// The gap a dragged tab would land in opens; the gaps are numbered from the top: gap `i` is before row `i`.
@Suite("Rows making room")
struct RowMakingRoomTests {
    private let rows = (0 ..< 4).map { _ in Workspace.ItemID() }

    private func opened(gap: Workspace.ItemID? = nil, drop: (owner: Workspace.ItemID, place: TabDropAction)? = nil)
        -> Int?
    {
        RowMakingRoom.gap(rows: rows, gap: gap, drop: drop)
    }

    @Test func `before a row the gap above it opens; after a row, the gap below; a split opens none`() {
        #expect(opened(drop: (rows[2], .moveBefore)) == 2)
        #expect(opened(drop: (rows[1], .moveAfter)) == 2)
        #expect(opened(drop: (rows[0], .moveBefore)) == 0, "the top")
        #expect(opened(drop: (rows[3], .moveAfter)) == 4, "after the last")
        #expect(opened(drop: (rows[1], .split(.left))) == nil)
        #expect(opened() == nil)
    }

    /// t450: a gap kept by its place stayed after a drop moved the rows above it, and two rows stayed apart, each over its
    /// neighbour. Named by the row under it, it opens before that row wherever the row now is, and not at all once the
    /// row has gone. Over a gap, the row the drag left does not count.
    @Test func `a gap is named by the row under it: it follows the row and goes with it`() {
        #expect(RowMakingRoom.gap(rows: rows, gap: rows[2], drop: nil) == 2)
        #expect(RowMakingRoom.gap(rows: [rows[1], rows[2], rows[3], rows[0]], gap: rows[2], drop: nil) == 1)
        #expect(RowMakingRoom.gap(rows: [rows[0], rows[1], rows[3]], gap: rows[2], drop: nil) == nil, "its row gone")
        #expect(opened(gap: rows[3], drop: (rows[0], .moveBefore)) == 3, "the gap first")
    }

    /// The owner, 2026-12-02: as a drag began, the rows made room around the dragged one, and everything jumped. Over its
    /// own place (its row, the gap just above or below it) a drop leaves it where it is: nothing opens until it leaves.
    @Test func `over its own place the dragged row opens nothing; past it a gap opens`() {
        func opened(gap: Workspace.ItemID?, drop: (owner: Workspace.ItemID, place: TabDropAction)?) -> Int? {
            RowMakingRoom.gap(rows: rows, gap: gap, drop: drop, dragged: rows[1])
        }
        #expect(opened(gap: rows[1], drop: nil) == nil, "the gap just above it")
        #expect(opened(gap: rows[2], drop: nil) == nil, "the gap just below it")
        #expect(opened(gap: nil, drop: (rows[1], .moveAfter)) == nil, "its own lower half")
        #expect(opened(gap: nil, drop: (rows[0], .moveAfter)) == nil, "the lower half of the row above")
        #expect(opened(gap: rows[3], drop: nil) == 3, "two rows down")
        #expect(opened(gap: rows[0], drop: nil) == 0, "above the row above")
    }
}
