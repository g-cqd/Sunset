public import ExtensionFoundation
public import Foundation
public import Observation
public import SunsetExtensionKit

/// A discovered native Sunset `.appex` extension paired with its cached manifest, grant state, and crash status.
public struct DiscoveredNativeExtension: Identifiable, Sendable {
    public var id: String { identity.bundleIdentifier }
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

    public var displayName: String { manifest?.displayName ?? identity.localizedName }
    public var symbol: String { manifest?.symbol ?? "puzzlepiece.extension" }
}

/// Discovers native Sunset `.appex` extensions via `AppExtensionPoint.Monitor`, caches manifests so startup
/// spawns zero extension processes, manages per-scope user grants, and tracks crash circuit breakers.
@MainActor
@Observable
public final class NativeExtensionRegistry {
    public internal(set) var extensions: [DiscoveredNativeExtension] = []
    public internal(set) var revision = 0

    @ObservationIgnored public let grantStore: NativeExtensionGrantStore
    @ObservationIgnored public let manifestCache: ExtensionManifestCache
    @ObservationIgnored public private(set) var circuitBreaker = ExtensionCircuitBreaker()

    @ObservationIgnored var monitorTask: Task<Void, Never>?
    @ObservationIgnored var activeMonitor: AppExtensionPoint.Monitor?
    @ObservationIgnored let bundledExtensionIDs: Set<String>

    public init(storageDirectory: URL? = nil, hostBundle: Bundle = .main) {
        self.grantStore = NativeExtensionGrantStore(directory: storageDirectory)
        self.manifestCache = ExtensionManifestCache(directory: storageDirectory)
        self.bundledExtensionIDs = Self.scanBundledExtensions(in: hostBundle)
    }

    /// All enabled extensions' declared pane kinds for Command Bar and New Tab menus.
    public var enabledPaneKinds: [(extension: DiscoveredNativeExtension, pane: SunsetExtensionManifest.PaneKindSpec)] {
        _ = revision
        return extensions.flatMap { ext -> [(DiscoveredNativeExtension, SunsetExtensionManifest.PaneKindSpec)] in
            guard isEnabled(ext.id), let manifest = ext.manifest else { return [] }
            return manifest.paneKinds.map { (ext, $0) }
        }
    }

    /// All enabled extensions' declared Command Bar commands (requires `commands.register` grant).
    public var enabledCommands: [(extension: DiscoveredNativeExtension, command: SunsetExtensionManifest.CommandSpec)] {
        _ = revision
        return extensions.flatMap { ext -> [(DiscoveredNativeExtension, SunsetExtensionManifest.CommandSpec)] in
            guard let grant = grantStore.grant(for: ext.id),
                grant.effectiveScopes.contains(.commandsRegister),
                let manifest = ext.manifest
            else { return [] }
            return manifest.commands.map { (ext, $0) }
        }
    }

    /// All enabled extensions that expose a live `"settings"` scene.
    public var extensionsWithSettings: [DiscoveredNativeExtension] {
        _ = revision
        return extensions.filter { isEnabled($0.id) && $0.manifest?.hasSettings == true }
    }

    public func isEnabled(_ bundleID: String) -> Bool {
        _ = revision
        return grantStore.grant(for: bundleID)?.enabled ?? false
    }

    public func extensionEntry(forBundleID bundleID: String) -> DiscoveredNativeExtension? {
        _ = revision
        return extensions.first { $0.id == bundleID }
    }

    public func extensionEntry(forDescriptorKind descriptorKind: String)
        -> (extension: DiscoveredNativeExtension, paneKind: String)?
    {
        _ = revision
        guard let paneKind = SunsetExtensionPointID.extensionPaneKind(from: descriptorKind) else { return nil }
        for ext in extensions {
            if let manifest = ext.manifest, manifest.paneKinds.contains(where: { $0.kind == paneKind }) {
                return (ext, paneKind)
            }
            if ext.id == paneKind { return (ext, paneKind) }
        }
        return nil
    }

    public func matchingFileHandler(for url: URL)
        -> (extension: DiscoveredNativeExtension, paneKind: String)?
    {
        _ = revision
        let extLower = url.pathExtension.lowercased()
        let filename = url.lastPathComponent
        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false

        for ext in extensions {
            guard let grant = grantStore.grant(for: ext.id),
                grant.effectiveScopes.contains(.filesHandlers),
                let manifest = ext.manifest
            else { continue }
            for handler in manifest.fileHandlers
            where (isDirectory && handler.handlesDirectories)
                || (!extLower.isEmpty && handler.extensions.contains(extLower))
                || handler.filenames.contains(filename)
            {
                return (ext, handler.paneKind)
            }
        }
        return nil
    }

    @discardableResult
    public func recordCrash(for bundleID: String, error: String?) -> Bool {
        let tripped = circuitBreaker.recordCrash(for: bundleID)
        if let idx = extensions.firstIndex(where: { $0.id == bundleID }) {
            extensions[idx].isCircuitTripped = tripped
            extensions[idx].lastError = error
        }
        revision &+= 1
        return tripped
    }

    public func resetCircuitBreaker(for bundleID: String) {
        circuitBreaker.reset(for: bundleID)
        if let idx = extensions.firstIndex(where: { $0.id == bundleID }) {
            extensions[idx].isCircuitTripped = false
            extensions[idx].lastError = nil
        }
        revision &+= 1
    }

    public func setEnabled(_ enabled: Bool, for bundleID: String) {
        if grantStore.grant(for: bundleID) == nil, let ext = extensionEntry(forBundleID: bundleID) {
            let requested = Set(ext.manifest?.requestedScopes ?? []).filter { $0.tier != .elevated }
            grantStore.approve(bundleIdentifier: bundleID, peer: nil, scopes: requested, enabled: enabled)
        } else {
            grantStore.setEnabled(enabled, for: bundleID)
        }
        revision &+= 1
    }

    public func setScope(_ scope: SunsetExtensionScope, granted: Bool, for bundleID: String) {
        grantStore.setScope(scope, granted: granted, for: bundleID)
        revision &+= 1
    }

    public func setInPrivate(_ allowed: Bool, for bundleID: String) {
        grantStore.setInPrivate(allowed, for: bundleID)
        revision &+= 1
    }

    public func setTerminalWritePolicy(_ policy: TerminalWritePolicy, for bundleID: String) {
        grantStore.setTerminalWritePolicy(policy, for: bundleID)
        revision &+= 1
    }
}
