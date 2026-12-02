import SunsetPane

/// Moving a dragged tab across Spaces in the same window: stepping via the sidebar's edge dwell, or dropping onto
/// another Space's icon (t457).
extension TabsModel {
    /// Whether `other` can receive the active drag: any non-current Space when a tab, kept entry, or split pane is
    /// being dragged (folders stay in their Space's Favorites; documents can be dropped directly in the Space).
    package func canDropDragged(ontoSpace other: SpaceModel) -> Bool {
        adoptDrag()
        guard other !== space else { return false }
        switch dragSource {
            case .tab, .favorite, .tile, .foreignEntry: return true
            case .folder, .document, nil: return false
        }
    }

    /// Drops the active drag directly onto another Space's icon (switches to it and lands the tab at the end of Today,
    /// keeping this window on `other` with the moved tab selected, t457).
    @discardableResult
    package func dropDragged(ontoSpace other: SpaceModel) -> Bool {
        guard canDropDragged(ontoSpace: other) else { return false }
        show(spaceInOrder: other)
        let destination = workspace.count
        guard dropDragged(in: .today(at: destination)) else { return false }
        if let moved = workspace.items.last { select(item: moved.id) }
        return true
    }

    /// The neighbour Space in `direction` (`-1` for previous / leading edge, `+1` for next / trailing edge), without
    /// wrapping past the ends; `nil` when already at that end or there is only one Space (t457).
    package func neighbourSpace(in direction: Int) -> SpaceModel? {
        guard direction == -1 || direction == 1, let spaces, let index = spaces.index(of: space) else { return nil }
        let target = index + direction
        guard spaces.spaces.indices.contains(target) else { return nil }
        return spaces.spaces[target]
    }

    /// Steps one Space in `direction` (`-1` leading / previous, `+1` trailing / next) without wrapping, sliding the
    /// sidebar list so a drag held at the edge lands in the adjacent Space (t457). Returns true when a step started.
    @discardableResult
    package func stepSpaceForDrag(in direction: Int) -> Bool {
        guard let target = neighbourSpace(in: direction) else { return false }
        slide(to: target, isNext: direction > 0)
        if dragged != nil { refreshDragTargets() }
        return true
    }
}
