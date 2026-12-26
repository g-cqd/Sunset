public import ExtensionFoundation
public import SunsetExtensionKit

/// A discovered native Sunset `.appex` extension paired with its cached manifest, grant state, and crash status.
public struct DiscoveredNativeExtension: Identifiable, Sendable {
    public var id: String {
        identity.bundleIdentifier
    }
    public let identity: AppExtensionIdentity
    public var manifest: SunsetExtensionManifest?
    public var isBundledFirstParty: Bool
    public var isCircuitTripped: Bool
    public var lastError: String?

    public init(
        identity: AppExtensionIdentity,
        manifest: SunsetExtensionManifest? = nil,
        isBundledFirstParty: Bool = false,
        isCircuitTripped: Bool = false,
        lastError: String? = nil
    ) {
        self.identity = identity
        self.manifest = manifest
        self.isBundledFirstParty = isBundledFirstParty
        self.isCircuitTripped = isCircuitTripped
        self.lastError = lastError
    }

    public var displayName: String {
        manifest?.displayName ?? identity.localizedName
    }
    public var symbol: String {
        manifest?.symbol ?? "puzzlepiece.extension"
    }
}
