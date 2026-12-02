package import SunsetPane

/// A drag that ends in another window than the one it started in. What is dragged is known to the window it started in
/// (`dragged`); the window it is over takes it up (`adoptDrag`), and, dropped, brings a tab of another Space to its own
/// (`bringDraggedHere`). The first window stays on its Space.
extension TabsModel {
    /// The window the drag under way started in (observed: every window's drop places show while it is set).
    package internal(set) static var dragOrigin: TabsModel? {
        get {
            DragUnderWay.shared.origin
        }
        set {
            DragUnderWay.shared.origin = newValue
            // The drag ended: the next is a row's only when a row says so.
            if newValue == nil { DragUnderWay.shared.rowHeight = nil }
        }
    }

    /// Whether a drag of tabs is under way over this window, started here or in another window (taken up then).
    package var hasDrag: Bool {
        adoptDrag()
    }

    /// Takes up a drag that started in another window, to be asked about and dropped here; true when there is one here now.
    @discardableResult
    package func adoptDrag() -> Bool {
        if dragged != nil { return true }
        guard let origin = Self.dragOrigin, origin !== self, let drag = origin.dragged else { return false }
        switch drag {
            case .item, .document:
                dragged = drag
            case .pane(let pane):
                // The pane of a split's row carries its tab; the pane alone does not leave its window.
                guard let item = origin.workspace.item(containing: pane) else { return false }
                dragged = .item(item.id)
            case .entry(let id):
                // The same entry where the profile is the same; another profile's comes as a tab.
                guard origin.keeper(of: id).favorites.entry(id) != nil else { return false }
                dragged = drag
        }
        return true
    }

    /// Dropped here: a tab of another Space (from another window, or from a Space this window stepped away from mid-drag)
    /// comes to this one, running, at its end (the drop then puts it in its place); the window it came from forgets the drag.
    package func bringDraggedHere() {
        if let origin = Self.dragOrigin, origin !== self {
            // A kept entry of another profile leaves it as a tab first.
            if case .entry(let id) = dragged, case .foreignEntry? = dragSource, let item = origin.release(entry: id) {
                dragged = .item(item)
            }
            if case .item(let id) = dragged, !workspace.items.contains(where: { $0.id == id }) {
                origin.give(item: id, to: space)
                restartForeignWebIfNeeded(for: id, from: origin.space)
            }
            origin.dragged = nil
            Self.dragOrigin = nil
            return
        }
        // Same window, stepped to another Space mid-drag (t457): transfer from `dragSourceSpace` into `space`.
        guard let source = dragSourceSpace, source !== space else { return }
        bringSameWindowDrag(from: source)
        dragSourceSpace = nil
    }

    private func bringSameWindowDrag(from source: SpaceModel) {
        if case .entry(let id) = dragged, case .foreignEntry? = dragSource,
            let released = releaseFromForeignSpace(entry: id, in: source)
        {
            dragged = .item(released)
        }
        if case .pane(let pane) = dragged, workspace.item(containing: pane) == nil,
            let item = source.tabs.item(containing: pane)
        {
            dragged = .item(item.id)
        }
        if case .item(let id) = dragged, !workspace.items.contains(where: { $0.id == id }) {
            transfer(item: id, from: source, to: space)
            restartForeignWebIfNeeded(for: id, from: source)
        }
    }

    /// Moves a tab from `source` to `destination` without switching either Space's viewers (used when a drag started in
    /// `source` and this window stepped to `destination` mid-drag, t457).
    private func transfer(item id: Workspace.ItemID, from source: SpaceModel, to destination: SpaceModel) {
        guard source !== destination else { return }
        guard let item = source.tabs.take(item: id) else { return }
        var moved: [PaneID: any PaneContent] = [:]
        var waiting: [PaneID: PaneDescriptor] = [:]
        for pane in item.panes {
            if let content = source.contents.removeValue(forKey: pane) {
                moved[pane] = content
            } else if let pending = source.pending.removeValue(forKey: pane) {
                waiting[pane] = pending
            }
        }
        destination.adopt([item], contents: moved, pending: waiting)
        syncStates()
        onChange()
    }

    /// Releases a kept entry from `source`'s Favorites (or `source`'s profile's Pinned grid) into `source`'s Today tabs
    /// so it can be moved into the current Space when stepping across profiles mid-drag.
    private func releaseFromForeignSpace(entry id: Favorites.NodeID, in source: SpaceModel) -> Workspace.ItemID? {
        let model: FavoritesModel? =
            if source.favorites.favorites.entry(id) != nil {
                source.favorites
            } else if let profilePinned = spaces?.profiles.profile(of: source.space).pinned,
                profilePinned.favorites.entry(id) != nil
            {
                profilePinned
            } else {
                nil
            }
        guard let model, let released = model.release(id) else { return nil }
        let waiting = released.home.filter { released.live[$0.key] == nil }
        source.adopt([released.item], contents: released.live, pending: waiting)
        return released.item.id
    }

    /// If `source` belongs to another profile, restarts web panes of `id` under this Space's profile.
    private func restartForeignWebIfNeeded(for id: Workspace.ItemID, from source: SpaceModel) {
        let sameProfile =
            spaces != nil
            ? source.space.profile == space.space.profile
            : source.favorites === space.favorites
        if !sameProfile, let item = workspace.items.first(where: { $0.id == id }) {
            space.restart(kind: PaneDescriptor.webKind, panes: Set(item.panes), by: self)
        }
    }

    /// Extracts the live contents and unloaded pending descriptors for `panes` out of this Space.
    func takeContentsAndPending(for panes: [PaneID]) -> (
        contents: [PaneID: any PaneContent],
        pending: [PaneID: PaneDescriptor]
    ) {
        var moved: [PaneID: any PaneContent] = [:]
        var waiting: [PaneID: PaneDescriptor] = [:]
        for pane in panes {
            if let content = contents.removeValue(forKey: pane) {
                moved[pane] = content
            } else if let pending = space.pending.removeValue(forKey: pane) {
                waiting[pane] = pending
            }
        }
        return (moved, waiting)
    }

    /// Gives the tab `item` to another Space, running, without this window following it.
    package func give(item id: Workspace.ItemID, to other: SpaceModel) {
        guard other !== space else { return }
        var tabs = workspace
        guard let item = tabs.take(item: id) else { return }
        let extracted = takeContentsAndPending(for: item.panes)
        workspace = tabs
        other.adopt([item], contents: extracted.contents, pending: extracted.pending)
        syncStates()
        onChange()
    }
}
