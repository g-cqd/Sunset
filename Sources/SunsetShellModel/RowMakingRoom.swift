package import CoreGraphics
package import SunsetPane

/// How far a tab's row moves aside while a tab is dragged over the list ("tabs move around to make room where the
/// dragged one goes"): the row a drop would go before moves down, the one it would go after moves up, each by half the
/// room; nothing for a split, nothing for the others.
package enum RowMakingRoom {
    /// The vertical offset of the row `row` for a drop `action` on `owner`, making `room` points between two rows.
    package static func offset<ID: Equatable>(
        of row: ID,
        rows: [ID],
        owner: ID,
        action: TabDropAction,
        room: CGFloat
    )
        -> CGFloat
    {
        guard let at = rows.firstIndex(of: owner), let index = rows.firstIndex(of: row) else { return 0 }
        // The gap the drop opens: between `above` and `above + 1`.
        let above: Int
        switch action {
            case .moveBefore: above = at - 1
            case .moveAfter: above = at
            case .split: return 0
        }
        if index == above { return -room / 2 }
        if index == above + 1 { return room / 2 }
        return 0
    }

    /// The same for a drag over the gap above the row `gap` (a drop before it) or, when over none, a drop `drop` on a row.
    /// The gap is named by its row, not its place (t450): a drop that moved the rows above it changed its place, so the
    /// gap was not forgotten and two rows stayed apart, each over its neighbour, until the sidebar was made again.
    package static func offset<ID: Equatable>(
        of row: ID,
        rows: [ID],
        gap: ID?,
        drop: (owner: ID, place: TabDropAction)?,
        room: CGFloat
    ) -> CGFloat {
        let overGap = gap.flatMap { below in rows.contains(below) ? (below, TabDropAction.moveBefore) : nil }
        guard let (owner, action) = overGap ?? drop.map({ ($0.owner, $0.place) }) else { return 0 }
        return offset(of: row, rows: rows, owner: owner, action: action, room: room)
    }
}
