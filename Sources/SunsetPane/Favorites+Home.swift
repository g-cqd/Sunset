import Foundation

extension Favorites.Home: Codable {
    private enum Key: String, CodingKey { case layout, focused, contents }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        self.init(
            layout: try container.decode(SplitLayout.self, forKey: .layout),
            focused: try container.decode(PaneID.self, forKey: .focused),
            contents: try container.paneContents(forKey: .contents)
        )
        guard holdsTogether else {
            throw DecodingError.dataCorruptedError(
                forKey: .layout,
                in: container,
                debugDescription: "a home that does not hold together"
            )
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: Key.self)
        try container.encode(layout, forKey: .layout)
        try container.encode(focused, forKey: .focused)
        try container.encode(paneContents: contents, of: layout.panes, forKey: .contents)
    }

    /// A copy of this home with fresh, unique `PaneID`s for every leaf, so opening or cloning an
    /// entry can never collide with an existing live pane and entangle two kept tabs.
    public func renamingPanes() -> Self {
        let names = Dictionary(uniqueKeysWithValues: layout.panes.map { ($0, PaneID()) })
        let freshLayout = layout.renaming(names)
        let freshFocused = names[focused] ?? freshLayout.panes[0]
        var freshContents: [PaneID: PaneDescriptor] = [:]
        for (old, descriptor) in contents {
            if let fresh = names[old] {
                freshContents[fresh] = descriptor
            }
        }
        return Favorites.Home(layout: freshLayout, focused: freshFocused, contents: freshContents)
    }
}
