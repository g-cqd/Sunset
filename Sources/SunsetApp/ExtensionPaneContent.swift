import ExtensionFoundation
import Foundation
import Observation
import SunsetConfig
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetPane
import SunsetRuntime
import SunsetShell
import SunsetShellModel
import SwiftUI

/// A Sunset pane whose UI is rendered out-of-process by a native ExtensionKit `.appex` (`EXHostViewController`),
/// communicating over hardened `NSSecureCoding`-only XPC authenticated via Mach `audit_token_t` and mediated by
/// `ExtensionBroker`.
@MainActor
@Observable
final class ExtensionPaneContent: PaneContent, PaneViewMaking {
    let sessionID = UUID()
    let bundleID: String
    let paneKind: String
    let identity: AppExtensionIdentity
    private let onChange: () -> Void

    private(set) var manifest: SunsetExtensionManifest?
    private(set) var title: String
    private(set) var detail: String?
    private(set) var glyph: PaneGlyph
    private(set) var progress: Double?
    private(set) var isEdited = false
    private(set) var closeWarning: String?
    private(set) var searchTerms: [String] = []
    private(set) var activeDirectory: String?

    private(set) var persistedState: [String: String]
    private(set) var focused = false
    private(set) var visible = false
    private(set) var reloadGeneration = 0
    private(set) var crashMessage: String?

    @ObservationIgnored var onExit: () -> Void = {}
    @ObservationIgnored var onFocusRequest: () -> Void = {}
    @ObservationIgnored private var activeConnection: NSXPCConnection?
    @ObservationIgnored private var persistTask: Task<Void, Never>?
    @ObservationIgnored private var currentTopInset: Double = 0

    init(
        extensionEntry: DiscoveredNativeExtension,
        paneKind: String,
        descriptor: PaneDescriptor,
        onChange: @escaping () -> Void
    ) {
        self.bundleID = extensionEntry.id
        self.paneKind = paneKind
        self.identity = extensionEntry.identity
        self.manifest = extensionEntry.manifest
        self.persistedState = descriptor.state
        self.onChange = onChange

        let paneSpec = extensionEntry.manifest?.paneKinds.first { $0.kind == paneKind }
        self.title = paneSpec?.displayName ?? extensionEntry.displayName
        self.glyph = .symbol(paneSpec?.symbol ?? extensionEntry.symbol)
        self.activeDirectory = descriptor.state["directory"] ?? descriptor.state["repo"]
    }

    var descriptor: PaneDescriptor {
        PaneDescriptor(kind: SunsetExtensionPointID.descriptorKind(for: paneKind), state: persistedState)
    }

    var isCircuitTripped: Bool {
        AppNativeExtensions.shared.registry.circuitBreaker.isTripped(for: bundleID)
    }

    func setState(focused: Bool, visible: Bool) {
        let changed = (self.focused != focused) || (self.visible != visible)
        self.focused = focused
        self.visible = visible
        if changed { sendContextUpdate() }
    }

    func updateTopInset(_ inset: Double) {
        guard abs(currentTopInset - inset) > 0.5 else { return }
        currentTopInset = inset
        sendContextUpdate()
    }

    func refreshTheme() {
        sendContextUpdate()
    }

    func pushGrantedScopes(_ scopes: [SunsetExtensionScope]) {
        sendHostMessage(.updateGrantedScopes(scopes))
    }

    func stop() {
        persistTask?.cancel()
        persistTask = nil
        sendHostMessage(.closePane(sessionID: sessionID))
        activeConnection?.invalidate()
        activeConnection = nil
        AppNativeExtensions.shared.unregisterLivePane(sessionID: sessionID)
    }

    func reload() {
        crashMessage = nil
        AppNativeExtensions.shared.registry.resetCircuitBreaker(for: bundleID)
        reloadGeneration &+= 1
    }

    func invokeCommand(_ commandID: String, arguments: [String: String]) {
        sendHostMessage(.invokeCommand(commandID: commandID, sessionID: sessionID, arguments: arguments))
    }

    func applyMetadata(_ metadata: SunsetPaneMetadata) {
        title = metadata.title.isEmpty ? title : metadata.title
        detail = metadata.detail
        glyph = .symbol(metadata.symbol)
        progress = metadata.progress
        isEdited = metadata.isEdited
        closeWarning = metadata.closeWarning
        searchTerms = metadata.searchTerms
        if let dir = metadata.activeDirectory { activeDirectory = dir }
    }

    func applyPersistedState(_ state: [String: String]) {
        persistedState = state
        persistTask?.cancel()
        let runtime = AppConfiguration.shared.runtime
        persistTask = runtime.task { @MainActor [weak self] in
            guard await runtime.sleep(for: .milliseconds(500)) else { return }
            self?.onChange()
        }
    }

    func attach(connection: NSXPCConnection) {
        activeConnection?.invalidate()
        guard let peer = PeerIdentityVerifier.verify(connection: connection),
            peer.isValid, peer.bundleIdentifier == bundleID
        else {
            connection.invalidate()
            activeConnection = nil
            crashMessage = "Peer code-signing identity verification failed"
            return
        }
        activeConnection = connection
        crashMessage = nil

        let registry = AppNativeExtensions.shared.registry
        let isBundled = registry.extensionEntry(forBundleID: bundleID)?.isBundledFirstParty ?? false
        registry.grantStore.verifyAndUpdatePin(peer: peer, isFirstPartyBundled: isBundled)
        if let grant = registry.grantStore.grant(for: bundleID) {
            sendHostMessage(.updateGrantedScopes(Array(grant.effectiveScopes)))
        }
        sendHostMessage(
            .openPane(
                sessionID: sessionID,
                kind: paneKind,
                state: persistedState,
                initialDirectory: activeDirectory
            )
        )
        sendContextUpdate()

        guard manifest == nil else { return }
        sendHostMessage(.describeManifest) { [weak self] reply in
            guard case .manifest(let fetched) = reply else { return }
            let runtime = Runtime.live
            runtime.task { @MainActor [weak self] in
                guard let self else { return }
                self.manifest = fetched
                registry.registerManifest(fetched, for: self.bundleID, peer: peer)
            }
        }
    }

    func handleDeactivation(error: (any Error)?) {
        activeConnection?.invalidate()
        activeConnection = nil
        if let error {
            _ = AppNativeExtensions.shared.registry.recordCrash(for: bundleID, error: error.localizedDescription)
            crashMessage = error.localizedDescription
        }
    }

    func makeView(_ context: PaneViewContext) -> AnyView {
        AnyView(ExtensionPaneView(content: self, context: context))
    }

    private func sendContextUpdate() {
        let theme = SunsetThemeContext(
            isDark: !AppConfiguration.shared.isLight,
            topInset: currentTopInset,
            focused: focused,
            visible: visible,
            isPrivateWindow: AppNativeExtensions.shared.isPrivateWindow(for: self)
        )
        sendHostMessage(.updateContext(sessionID: sessionID, context: theme))
    }

    private func sendHostMessage(
        _ message: SunsetHostToExtensionMessage,
        onReply: (@Sendable (SunsetExtensionReply) -> Void)? = nil
    ) {
        guard let connection = activeConnection,
            let payload = try? SunsetExtensionCodec.encode(message),
            let proxy = connection.remoteObjectProxyWithErrorHandler({ _ in }) as? any SunsetExtensionXPCChannel
        else { return }
        proxy.deliverHostFrame(payload, attachment: nil) { data, _ in
            guard let onReply, let data,
                let decoded = try? SunsetExtensionCodec.decode(SunsetExtensionReply.self, from: data)
            else { return }
            onReply(decoded)
        }
    }
}
