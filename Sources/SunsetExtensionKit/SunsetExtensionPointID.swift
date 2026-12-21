/// Constants and pane-kind identifier helpers shared between Sunset and native Sunset extensions.
public enum SunsetExtensionPointID {
    public static let panePointName = "sunset-pane"
    public static let productionHostBundleID = "studio.aemi.sunset"
    public static let developmentHostBundleID = "studio.aemi.sunset.dev"
    public static let paneSceneID = "pane"
    public static let settingsSceneID = "settings"
    public static let sidebarSceneID = "sidebar"
    public static let paneKindPrefix = "ext."

    public static func fullIdentifier(hostBundleID: String) -> String {
        "\(hostBundleID).\(panePointName)"
    }

    public static func descriptorKind(for paneKind: String) -> String {
        paneKind.hasPrefix(paneKindPrefix) ? paneKind : "\(paneKindPrefix)\(paneKind)"
    }

    public static func extensionPaneKind(from descriptorKind: String) -> String? {
        guard descriptorKind.hasPrefix(paneKindPrefix) else { return nil }
        let stripped = String(descriptorKind.dropFirst(paneKindPrefix.count))
        return stripped.isEmpty ? nil : stripped
    }
}
