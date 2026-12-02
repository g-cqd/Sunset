package import SunsetPane

/// A row being dragged leaves its place empty until the drop (the owner, 2026-12-02: "faded, or even transparent"): the
/// row itself, every row of a selection dragged, the rows inside a folder dragged, a pane's row of a split.
extension TabsModel {
    /// Whether the sidebar row `row` is being dragged away.
    package func isDraggedAway(_ row: RowTarget) -> Bool {
        if let selection = draggedSelection, selection.contains(row) { return true }
        switch (dragged, row) {
            case (.item(let dragged), .tab(let id)):
                return dragged == id
            case (.entry(let dragged), .node(let id)):
                // It, or a folder above it.
                let tree = keeper(of: id).favorites
                var node: Favorites.NodeID? = id
                while let current = node {
                    if current == dragged { return true }
                    node = tree.location(of: current)?.parent
                }
                return false
            default:
                return false
        }
    }

    /// Whether the row of the pane `pane`, in a split's rows, is being dragged away.
    package func isDraggedAway(pane: PaneID) -> Bool {
        dragged == .pane(pane)
    }
}
