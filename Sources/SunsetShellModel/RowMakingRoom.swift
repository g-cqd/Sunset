package import SunsetPane

/// Where a list of sidebar rows opens a slot while a tab is dragged over it ("tabs move around to make room where the
/// dragged one goes"): the gap the drop would land in, between two rows, opens as tall as the dragged row, and the rows
/// below move down. Not for a split, nor over the dragged row's own place.
package enum RowMakingRoom {
    /// The gap that opens: `index` is before the row at `index`, `rows.count` after the last; nil when none does.
    ///
    /// - `gap`: the gap the drag is over, named by the row under it (t450: kept by its place, it outlived a drop that
    ///   moved the rows above it, and two rows stayed over each other).
    /// - `drop`: else, the row the drag is over and the half it is in (before or after it; a split opens nothing).
    /// - `dragged`: the row dragged, when it is in `rows`: over its own place (the gap just above or below it) a drop
    ///   leaves it where it is, so nothing opens until it leaves its slot (the owner, 2026-12-02: "everything jumps").
    package static func gap<ID: Equatable>(
        rows: [ID],
        gap: ID?,
        drop: (owner: ID, place: TabDropAction)?,
        dragged: ID? = nil
    ) -> Int? {
        let index: Int
        if let gap, let below = rows.firstIndex(of: gap) {
            index = below
        } else if let drop, let at = rows.firstIndex(of: drop.owner) {
            switch drop.place {
                case .moveBefore: index = at
                case .moveAfter: index = at + 1
                case .split: return nil
            }
        } else {
            return nil
        }
        if let dragged, let own = rows.firstIndex(of: dragged), index == own || index == own + 1 { return nil }
        return index
    }
}
