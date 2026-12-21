public import ExtensionFoundation

/// Constants and `AppExtensionPoint` definitions shared between Sunset (host) and native Sunset extensions.
public enum SunsetExtensionPointID {
    /// Extension point short name compiled into Sunset's `.appexpt` metadata.
    public static let panePointName = "sunset-pane"
    /// Production Sunset bundle identifier.
    public static let productionHostBundleID = "studio.aemi.sunset"
    /// Development Sunset bundle identifier.
    public static let developmentHostBundleID = "studio.aemi.sunset.dev"
    /// Standard ExtensionKit scene identifier for a pane tab/split view.
    public static let paneSceneID = "pane"
    /// Standard ExtensionKit scene identifier for an extension's Settings UI inside Sunset Settings.
    public static let settingsSceneID = "settings"
    /// Optional ExtensionKit scene identifier for a Library sidebar panel.
    public static let sidebarSceneID = "sidebar"
    /// Prefix used in `PaneDescriptor.kind` for extension-backed panes (`"ext.<extensionKind>"`).
    public static let paneKindPrefix = "ext."

    /// Full extension point identifier for a given host bundle identifier.
    public static func fullIdentifier(hostBundleID: String) -> String {
        "\(hostBundleID).\(panePointName)"
    }

    /// Formats a `PaneDescriptor.kind` for an extension pane kind (idempotent if already prefixed).
    public static func descriptorKind(for paneKind: String) -> String {
        paneKind.hasPrefix(paneKindPrefix) ? paneKind : "\(paneKindPrefix)\(paneKind)"
    }

    /// Strips the `"ext."` prefix from a `PaneDescriptor.kind`, returning `nil` for built-in kinds.
    public static func extensionPaneKind(from descriptorKind: String) -> String? {
        guard descriptorKind.hasPrefix(paneKindPrefix) else { return nil }
        let stripped = String(descriptorKind.dropFirst(paneKindPrefix.count))
        return stripped.isEmpty ? nil : stripped
    }
}

extension AppExtensionPoint {
    /// Extension point hosted by Sunset for native UI panes, settings scenes, and workspace integrations.
    @Definition
    public static var sunsetPane: AppExtensionPoint {
        Name("sunset-pane")
        UserInterface(true)
        Scope(restriction: .none)
    }
}
