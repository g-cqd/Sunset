import Foundation
import SunsetAppCore
import SunsetConfig
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetPane
import SunsetShellModel
import SunsetStorage

/// Sunset's native ExtensionKit host runtime, bridging `NativeExtensionRegistry` and `ExtensionBroker` to
/// Sunset's workspaces, panes, terminals, documents, web tabs, dialogs, and Settings.
@MainActor
final class AppNativeExtensions {
    static let shared = AppNativeExtensions()

    let registry: NativeExtensionRegistry
    private(set) lazy var broker = ExtensionBroker(grantStore: registry.grantStore, delegate: self)

    var livePanes: [UUID: WeakPane] = [:]
    var statusItems: [String: StatusItem] = [:]
    /// Canonical paths explicitly picked by the user via `openFilePanel`, strictly scoped per extension bundle ID.
    var userPickedPathsByBundle: [String: Set<String>] = [:]

    struct StatusItem: Equatable {
        let bundleID: String
        let text: String?
        let symbol: String?
        let tooltip: String?
    }

    final class WeakPane {
        weak var value: ExtensionPaneContent?
        init(_ value: ExtensionPaneContent) {
            self.value = value
        }
    }

    private init() {
        let storageDir = URL(filePath: StoragePlaces.current.directory)
            .appendingPathComponent("NativeExtensions", isDirectory: true)
        self.registry = NativeExtensionRegistry(storageDirectory: storageDir)
    }

    func start() {
        guard !ManagedPolicy.current.forbidsExtensions else { return }
        registry.start()
    }

    func registerLivePane(_ pane: ExtensionPaneContent) {
        livePanes[pane.sessionID] = WeakPane(pane)
    }

    func unregisterLivePane(sessionID: UUID) {
        livePanes[sessionID] = nil
    }

    func broadcastGrantedScopes(for bundleID: String) {
        let grant = registry.grantStore.grant(for: bundleID)
        let scopes = Array(grant?.effectiveScopes ?? [])
        if grant?.enabled != true {
            statusItems[bundleID] = nil
            userPickedPathsByBundle[bundleID] = nil
            broker.revokeSessionApprovals(for: bundleID)
        } else {
            if !scopes.contains(.terminalWrite) { broker.revokeSessionApprovals(for: bundleID) }
            if !scopes.contains(.filesWorkspace) { userPickedPathsByBundle[bundleID] = nil }
        }
        for pane in livePanes.values.compactMap(\.value) where pane.bundleID == bundleID {
            pane.pushGrantedScopes(scopes)
        }
    }

    func isPrivateWindow(for pane: ExtensionPaneContent) -> Bool {
        for entry in TabRegistry.shared.allWindows() where entry.tabs.isPrivateWindow {
            for item in entry.tabs.workspace.items {
                for paneID in item.panes where entry.tabs.content(paneID) === pane {
                    return true
                }
            }
        }
        return false
    }

    func makePane(for descriptor: PaneDescriptor, onChange: @escaping () -> Void) -> ExtensionPaneContent? {
        guard !ManagedPolicy.current.forbidsExtensions else { return nil }
        guard let match = registry.extensionEntry(forDescriptorKind: descriptor.kind) else { return nil }
        guard registry.isEnabled(match.extension.id) else { return nil }
        let pane = ExtensionPaneContent(
            extensionEntry: match.extension,
            paneKind: match.paneKind,
            descriptor: descriptor,
            onChange: onChange
        )
        registerLivePane(pane)
        return pane
    }

    func descriptorForMatchingFile(_ path: String) -> PaneDescriptor? {
        guard !ManagedPolicy.current.forbidsExtensions else { return nil }
        let url = URL(filePath: path)
        guard let match = registry.matchingFileHandler(for: url) else { return nil }
        let ext = url.pathExtension.lowercased()
        let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
        var state: [String: String] = [:]
        if isDir {
            state["directory"] = path
            state["repo"] = path
        } else if ext == "patch" || ext == "diff" {
            state["patch"] = path
        } else {
            state["file"] = path
        }
        return PaneDescriptor(kind: SunsetExtensionPointID.descriptorKind(for: match.paneKind), state: state)
    }

    func openNewPane(
        extensionEntry: DiscoveredNativeExtension,
        paneKind: SunsetExtensionManifest.PaneKindSpec,
        extraState: [String: String] = [:],
        in tabs: TabsModel? = nil
    ) {
        var state = extraState
        if paneKind.supportsDirectory, state["directory"] == nil, state["repo"] == nil,
            let dir = activeTerminalDirectory(includePrivate: false)
        {
            state["directory"] = dir
        }
        let descriptor = PaneDescriptor(
            kind: SunsetExtensionPointID.descriptorKind(for: paneKind.kind),
            state: state
        )
        if let tabs { tabs.newTab(descriptor) } else { AppActions.shared.newTab(kind: descriptor) }
    }

    func invokeCommand(
        extensionEntry: DiscoveredNativeExtension,
        command: SunsetExtensionManifest.CommandSpec,
        in tabs: TabsModel?
    ) {
        if let existing = livePanes.values.compactMap(\.value).first(where: { $0.bundleID == extensionEntry.id }) {
            existing.invokeCommand(command.id, arguments: [:])
            return
        }
        if let firstPane = extensionEntry.manifest?.paneKinds.first {
            openNewPane(
                extensionEntry: extensionEntry,
                paneKind: firstPane,
                extraState: ["command": command.id],
                in: tabs
            )
        }
    }
}
