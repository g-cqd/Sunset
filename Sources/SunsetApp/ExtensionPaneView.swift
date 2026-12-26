// @dl:disable near-clone -- recovery overlay mirrors WebPaneView error view using shared Design tokens
import SunsetConfig
import SunsetExtensionKit
import SunsetShell
import SwiftUI

/// SwiftUI shell hosting an `EXHostViewController` plus inline crash recovery, theme/inset syncing, and
/// 3-strikes circuit-breaker UX.
struct ExtensionPaneView: View {
    @Bindable var content: ExtensionPaneContent
    let context: PaneViewContext

    var body: some View {
        ZStack {
            if content.isCircuitTripped || content.crashMessage != nil {
                recoveryView
            } else {
                ExtensionSceneHostView(
                    identity: content.identity,
                    sceneID: SunsetExtensionPointID.paneSceneID,
                    reloadGeneration: content.reloadGeneration,
                    bundleID: content.bundleID,
                    manifestProvider: { content.manifest },
                    onActivate: { connection in content.attach(connection: connection) },
                    onDeactivate: { error in content.handleDeactivation(error: error) }
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: context.topInset, initial: true) { _, inset in
            content.updateTopInset(Double(inset))
        }
        .onChange(of: AppConfiguration.shared.isLight) { _, _ in
            content.refreshTheme()
        }
        .simultaneousGesture(TapGesture().onEnded { content.onFocusRequest() })
    }

    private var recoveryView: some View {
        VStack(spacing: Design.Space.m) {
            Image(systemName: content.isCircuitTripped ? "exclamationmark.shield" : "arrow.clockwise.circle")
                .font(.system(size: Design.Symbol.hero))
                .foregroundStyle(.secondary)
            Text(
                content.isCircuitTripped
                    ? "“\(content.title)” paused after repeated crashes"
                    : "“\(content.title)” stopped unexpectedly"
            )
            .font(Design.Text.title)
            if let message = content.crashMessage, !message.isEmpty {
                Text(message)
                    .font(Design.Text.detail)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: Design.Width.sheet)
            }
            Button(content.isCircuitTripped ? "Reset & Reload" : "Reload Extension") {
                content.reload()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(Design.Space.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
