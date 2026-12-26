import AppKit
import ExtensionFoundation
import ExtensionKit
import Foundation
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetRuntime
import SwiftUI

/// Reusable `NSViewControllerRepresentable` hosting any ExtensionKit scene (`"pane"`, `"settings"`, `"sidebar"`)
/// with hardened `NSSecureCoding` XPC wiring and fail-closed `audit_token_t` peer verification before broker dispatch.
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
                    connection: connection,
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

    /// Exports `SunsetHostXPCChannel` on the host side of each extension scene connection.
    /// Verifies the peer's Mach `audit_token_t` synchronously before dispatching any broker request (preventing
    /// race windows where a tampered extension calls broker RPCs before pin verification completes).
    // @dl:disable near-clone -- XPC host channel receiver conforms to SunsetHostXPCChannel protocol
    private final class BrokerReceiver: NSObject, SunsetHostXPCChannel, @unchecked Sendable {
        let bundleID: String
        weak var connection: NSXPCConnection?
        let manifestProvider: @MainActor () -> SunsetExtensionManifest?

        init(
            bundleID: String,
            connection: NSXPCConnection,
            manifestProvider: @escaping @MainActor () -> SunsetExtensionManifest?
        ) {
            self.bundleID = bundleID
            self.connection = connection
            self.manifestProvider = manifestProvider
        }
        // @dl:enable near-clone

        func deliverExtensionFrame(
            _ payload: NSData,
            attachment: FileHandle?,
            withReply reply: @escaping @Sendable (NSData?, FileHandle?) -> Void
        ) {
            _ = attachment
            let decodedRequest = try? SunsetExtensionCodec.decode(SunsetBrokerRequest.self, from: payload)
            // Verify Mach audit_token_t directly on the incoming XPC thread before hopping to MainActor.
            let peer = connection.flatMap { PeerIdentityVerifier.verify(connection: $0) }
            Runtime.live.task { @MainActor [bundleID, manifestProvider] in
                guard let request = decodedRequest else {
                    reply(try? SunsetExtensionCodec.encode(SunsetBrokerResponse.error("Malformed broker request")), nil)
                    return
                }
                guard let peer, peer.isValid, peer.bundleIdentifier == bundleID else {
                    let denied = SunsetBrokerResponse.denied(
                        scope: request.requiredScope,
                        reason: "Peer code-signing identity verification failed"
                    )
                    reply(try? SunsetExtensionCodec.encode(denied), nil)
                    return
                }
                let registry = AppNativeExtensions.shared.registry
                let isBundled = registry.extensionEntry(forBundleID: bundleID)?.isBundledFirstParty ?? false
                registry.grantStore.verifyAndUpdatePin(peer: peer, isFirstPartyBundled: isBundled)

                let manifest =
                    manifestProvider()
                    ?? registry.extensionEntry(forBundleID: bundleID)?.manifest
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
