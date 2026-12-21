public import Foundation

extension Favorites {
    /// Takes the entry `id` out whole, as it is (its name, icon, command, home, and its live tab when it is open), to be
    /// put among other kept entries (the Favorites and the Pinned grid). Nil for a folder, and for an id that is not there.
    public mutating func takeEntry(_ id: NodeID) -> Entry? {
        guard entry(id) != nil, case .entry(let entry)? = take(id) else { return nil }
        return entry
    }

    /// Puts an entry in as it is, in `parent` (the top for nil) at `index` (the end for nil). False when `parent` is
    /// not a folder.
    ///
    /// If `entry` collides with an existing entry's `NodeID` or any `PaneID`, the incoming entry's colliding IDs
    /// are refreshed so two entries can never become entangled.
    @discardableResult
    public mutating func insert(_ entry: Entry, in parent: NodeID? = nil, at index: Int? = nil) -> Bool {
        var used: Set<PaneID> = []
        for existing in entries {
            used.formUnion(existing.home.layout.panes)
            if let open = existing.open { used.formUnion(open.panes) }
        }
        let freshHome = used.isDisjoint(with: entry.home.layout.panes) ? entry.home : entry.home.renamingPanes()
        let freshID = self.entry(entry.id) == nil ? entry.id : NodeID()
        var sanitized = Entry(
            id: freshID,
            title: entry.title,
            icon: entry.icon,
            home: freshHome,
            open: entry.open
        )
        sanitized.command = entry.command
        sanitized.commandSeal = entry.commandSeal
        return insert([.entry(sanitized)], into: parent, at: index)
    }
}
