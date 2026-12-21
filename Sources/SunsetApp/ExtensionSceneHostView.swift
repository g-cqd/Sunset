import AppKit
import ExtensionFoundation
import ExtensionKit
import Foundation
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetShell
import SwiftUI

/// SwiftUI shell hosting an `EXHostViewController` plus inline crash recovery and 3-strikes circuit-breaker UX.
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
        .simultaneousGesture(TapGesture().onEnded { content.onFocusRequest() })
    }

    private var recoveryView: some View {
        VStack(spacing: Design.Space.m) {
            Image(systemName: content.isCircuitTripped ? "exclamationmark.shield" : "arrow.clockwise.circle")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)
            Text(
                content.isCircuitTripped
                    ? "“\(content.title)” paused after repeated crashes"
                    : "“\(content.title)” stopped unexpectedly"
            )
            .font(.headline)
            if let message = content.crashMessage, !message.isEmpty {
                Text(message)
                    .font(Design.Text.detail)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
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

/// Reusable `NSViewControllerRepresentable` hosting any ExtensionKit scene (`"pane"`, `"settings"`, `"sidebar"`)
/// with hardened `NSSecureCoding` XPC wiring and broker dispatch.
struct ExtensionSceneHostView: NSViewControllerRepresentable {
    let identity: AppExtensionIdentity
    let sceneID: String
    let reloadGeneration: Int
    let bundleID: String
    let manifestProvider: @MainActor () -> SunsetExtensionManifest?
    let onActivate: @MainActor (NSXPCConnection) -> Void
    let onDeactivate: @MainActor ((any Error)?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            bundleID: bundleID,
            manifestProvider: manifestProvider,
            onActivate: onActivate,
            onDeactivate: onDeactivate
        )
    }

    func makeNSViewController(context: Context) -> EXHostViewController {
        let vc = EXHostViewController()
        vc.delegate = context.coordinator
        vc.configuration = EXHostViewController.Configuration(appExtension: identity, sceneID: sceneID)
        context.coordinator.lastGeneration = reloadGeneration
        return vc
    }

    func updateNSViewController(_ vc: EXHostViewController, context: Context) {
        if context.coordinator.lastGeneration != reloadGeneration
            || vc.configuration?.appExtension.bundleIdentifier != identity.bundleIdentifier
            || vc.configuration?.sceneID != sceneID
        {
            context.coordinator.lastGeneration = reloadGeneration
            vc.configuration = EXHostViewController.Configuration(appExtension: identity, sceneID: sceneID)
        }
    }

    @MainActor
    final class Coordinator: NSObject, EXHostViewControllerDelegate {
        let bundleID: String
        let manifestProvider: @MainActor () -> SunsetExtensionManifest?
        let onActivate: @MainActor (NSXPCConnection) -> Void
        let onDeactivate: @MainActor ((any Error)?) -> Void
        var lastGeneration = 0

        init(
            bundleID: String,
            manifestProvider: @escaping @MainActor () -> SunsetExtensionManifest?,
            onActivate: @escaping @MainActor (NSXPCConnection) -> Void,
            onDeactivate: @escaping @MainActor ((any Error)?) -> Void
        ) {
            self.bundleID = bundleID
            self.manifestProvider = manifestProvider
            self.onActivate = onActivate
            self.onDeactivate = onDeactivate
        }

        func hostViewControllerDidActivate(_ viewController: EXHostViewController) {
            do {
                let connection = try viewController.makeXPCConnection()
                connection.remoteObjectInterface = SunsetXPCInterfaces.extensionChannel()
                connection.exportedInterface = SunsetXPCInterfaces.hostChannel()
                connection.exportedObject = BrokerReceiver(
                    bundleID: bundleID,
                    manifestProvider: manifestProvider
                )
                connection.resume()
                onActivate(connection)
            } catch {
                onDeactivate(error)
            }
        }

        func hostViewControllerWillDeactivate(_ viewController: EXHostViewController, error: (any Error)?) {
            onDeactivate(error)
        }
    }

    private final class BrokerReceiver: NSObject, SunsetHostXPCChannel, @unchecked Sendable {
        let bundleID: String
        let manifestProvider: @MainActor () -> SunsetExtensionManifest?

        init(bundleID: String, manifestProvider: @escaping @MainActor () -> SunsetExtensionManifest?) {
            self.bundleID = bundleID
            self.manifestProvider = manifestProvider
        }

        func deliverExtensionFrame(
            _ payload: NSData,
            attachment: FileHandle?,
            withReply reply: @escaping @Sendable (NSData?, FileHandle?) -> Void
        ) {
            _ = attachment
            let decodedRequest = try? SunsetExtensionCodec.decode(SunsetBrokerRequest.self, from: payload)
            Task { @MainActor [bundleID, manifestProvider] in
                guard let request = decodedRequest else {
                    reply(try? SunsetExtensionCodec.encode(SunsetBrokerResponse.error("Malformed broker request")), nil)
                    return
                }
                let manifest =
                    manifestProvider()
                    ?? AppNativeExtensions.shared.registry.extensionEntry(forBundleID: bundleID)?.manifest
                    ?? SunsetExtensionManifest(
                        id: bundleID,
                        displayName: bundleID,
                        summary: "",
                        version: "0",
                        requestedScopes: []
                    )
                let response = await AppNativeExtensions.shared.broker.handle(
                    request,
                    from: bundleID,
                    manifest: manifest
                )
                reply(try? SunsetExtensionCodec.encode(response), nil)
            }
        }
    }
}
