import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetShell
import SwiftUI

/// Hosts an extension's live `"settings"` scene directly inside Sunset Settings when selected in the Settings list.
struct ExtensionSettingsSceneView: View {
    let extensionEntry: DiscoveredNativeExtension
    @State private var reloadGeneration = 0
    @State private var errorMessage: String?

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
                    onActivate: { _ in errorMessage = nil },
                    onDeactivate: { err in if let err { errorMessage = err.localizedDescription } }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
