public import ExtensionFoundation

extension AppExtensionPoint {
    /// Extension point hosted by Sunset for native UI panes, settings scenes, and workspace integrations.
    @Definition
    public static var sunsetPane: AppExtensionPoint {
        Name("sunset-pane")
        UserInterface(true)
        Scope(restriction: .none)
    }
}
