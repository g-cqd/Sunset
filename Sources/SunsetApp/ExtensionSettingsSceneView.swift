import Foundation
import SunsetConfig
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetShell
import SwiftUI

/// Hosts an extension's live `"settings"` scene directly inside Sunset Settings when selected in the Settings list.
struct ExtensionSettingsSceneView: View {
    let extensionEntry: DiscoveredNativeExtension
    @State private var sessionID = UUID()
    @State private var reloadGeneration = 0
    @State private var errorMessage: String?
    @State private var activeConnection: NSXPCConnection?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Design.Space.s) {
                Image(systemName: extensionEntry.symbol)
                Text("Extensions \u{203A} \(extensionEntry.displayName)")
                    .font(.headline)
                Spacer()
                if let ver = extensionEntry.manifest?.version, !ver.isEmpty {
                    Text("v\(ver)").font(Design.Text.detail).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Design.Space.l)
            .padding(.vertical, Design.Space.m)
            Divider()

            if let errorMessage {
                VStack(spacing: Design.Space.m) {
                    Text("Settings view unavailable").font(.headline)
                    Text(errorMessage).font(Design.Text.detail).foregroundStyle(.secondary)
                    Button("Retry") {
                        self.errorMessage = nil
                        reloadGeneration &+= 1
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ExtensionSceneHostView(
                    identity: extensionEntry.identity,
                    sceneID: SunsetExtensionPointID.settingsSceneID,
                    reloadGeneration: reloadGeneration,
                    bundleID: extensionEntry.id,
                    manifestProvider: { extensionEntry.manifest },
                    onActivate: { connection in attachSettingsConnection(connection) },
                    onDeactivate: { err in
                        activeConnection?.invalidate()
                        activeConnection = nil
                        if let err { errorMessage = err.localizedDescription }
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: AppConfiguration.shared.isLight) { _, _ in
            pushThemeContext()
        }
        .onDisappear {
            activeConnection?.invalidate()
            activeConnection = nil
        }
    }

    private func attachSettingsConnection(_ connection: NSXPCConnection) {
        activeConnection?.invalidate()
        guard let peer = PeerIdentityVerifier.verify(connection: connection),
            peer.isValid, peer.bundleIdentifier == extensionEntry.id
        else {
            connection.invalidate()
            activeConnection = nil
            errorMessage = "Peer code-signing identity verification failed"
            return
        }
        activeConnection = connection
        errorMessage = nil
        pushThemeContext()
    }

    private func pushThemeContext() {
        let context = SunsetThemeContext(isDark: !AppConfiguration.shared.isLight, focused: true, visible: true)
        guard let connection = activeConnection,
            let payload = try? SunsetExtensionCodec.encode(
                SunsetHostToExtensionMessage.updateContext(sessionID: sessionID, context: context)
            ),
            let proxy = connection.remoteObjectProxyWithErrorHandler({ _ in }) as? any SunsetExtensionXPCChannel
        else { return }
        proxy.deliverHostFrame(payload, attachment: nil) { _, _ in }
    }
}
