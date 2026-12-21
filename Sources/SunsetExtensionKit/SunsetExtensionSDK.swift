public import ExtensionFoundation
public import ExtensionKit
public import Foundation
public import Observation

/// Base protocol for Sunset UI extensions.
///
/// Explicitly binds `Configuration == AppExtensionSceneConfiguration` so `ExtensionKit`'s `AppExtension.main()`
/// UI entry point is always selected (preventing the macOS 26 error-14 opaque `some AppExtensionConfiguration`
/// trap).
public protocol SunsetPaneAppExtension: AppExtension where Configuration == AppExtensionSceneConfiguration {
    /// Static manifest describing pane kinds, settings, commands, file handlers, and requested scopes.
    static var manifest: SunsetExtensionManifest { get }
}

/// Extension-side bridge managing the XPC connection back to Sunset and exposing reactive pane/theme state to
/// SwiftUI scenes (`"pane"`, `"settings"`, `"sidebar"`).
@MainActor
@Observable
public final class SunsetExtensionBridge {
    /// Active pane session identifier assigned by Sunset.
    public private(set) var sessionID = UUID()
    /// Active pane kind (without `"ext."` prefix).
    public private(set) var paneKind = ""
    /// Latest persisted state dictionary supplied by Sunset.
    public private(set) var state: [String: String] = [:]
    /// Initial directory passed when Sunset opened this pane (for example active terminal CWD).
    public private(set) var initialDirectory: String?
    /// Latest Sunset appearance, accent, inset, focus, and visibility context.
    public private(set) var theme = SunsetThemeContext()
    /// Latest scopes granted to this extension by the user in Sunset.
    public private(set) var grantedScopes: Set<SunsetExtensionScope> = SunsetExtensionScope.baselineSet
    /// Optional command handler invoked when the user triggers a registered Command Bar action.
    public var onCommand: ((String, [String: String]) -> Void)?
    /// Optional pane-open handler invoked whenever Sunset opens or re-opens a pane in this scene.
    public var onOpenPane: ((String, [String: String], String?) -> Void)?

    private let manifest: SunsetExtensionManifest
    private var connection: NSXPCConnection?

    public init(manifest: SunsetExtensionManifest) {
        self.manifest = manifest
    }

    /// Accepts an incoming `NSXPCConnection` from Sunset (safe to call from any XPC listener queue or MainActor).
    nonisolated public func accept(connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = SunsetXPCInterfaces.extensionChannel()
        connection.remoteObjectInterface = SunsetXPCInterfaces.hostChannel()
        let receiver = Receiver(bridge: self)
        connection.exportedObject = receiver
        let box = ConnectionBox(connection: connection)
        connection.invalidationHandler = { [weak self] in
            Task { @MainActor in self?.connection = nil }
        }
        connection.resume()
        Task { @MainActor in
            self.connection = box.connection
        }
        return true
    }

    /// Sends a capability-brokered request to Sunset and awaits its typed response.
    public func send(_ request: SunsetBrokerRequest, attachment: FileHandle? = nil) async -> SunsetBrokerResponse {
        guard let connection else {
            return .error("Not connected to Sunset host")
        }
        let encoded: NSData
        do {
            encoded = try SunsetExtensionCodec.encode(request)
        } catch {
            return .error(error.localizedDescription)
        }
        return await withCheckedContinuation { continuation in
            let proxy =
                connection.remoteObjectProxyWithErrorHandler { error in
                    continuation.resume(returning: .error(error.localizedDescription))
                } as? any SunsetHostXPCChannel
            guard let proxy else {
                continuation.resume(returning: .error("Invalid Sunset host XPC proxy"))
                return
            }
            proxy.deliverExtensionFrame(encoded, attachment: attachment) { replyData, _ in
                guard let replyData,
                    let decoded = try? SunsetExtensionCodec.decode(SunsetBrokerResponse.self, from: replyData)
                else {
                    continuation.resume(returning: .error("Malformed response from Sunset host"))
                    return
                }
                continuation.resume(returning: decoded)
            }
        }
    }

    // MARK: - Ergonomic Host Actions

    public func updateMetadata(_ metadata: SunsetPaneMetadata) {
        let id = sessionID
        Task { _ = await send(.updateMetadata(sessionID: id, metadata: metadata)) }
    }

    public func persistState(_ newState: [String: String]) {
        state = newState
        let id = sessionID
        Task { _ = await send(.persistState(sessionID: id, state: newState)) }
    }

    public func requestFocus() {
        let id = sessionID
        Task { _ = await send(.requestFocus(sessionID: id)) }
    }

    public func activeTerminalDirectory() async -> String? {
        if case .directory(let dir) = await send(.activeTerminalDirectory) { return dir }
        return nil
    }

    public func openFileInSunset(_ path: String, line: Int? = nil, split: Bool = true) async -> Bool {
        switch await send(.openFile(path: path, line: line, split: split)) {
            case .ok, .paneOpened: true
            default: false
        }
    }

    // MARK: - Incoming Dispatch

    fileprivate func handleHostMessage(_ message: SunsetHostToExtensionMessage) -> SunsetExtensionReply {
        switch message {
            case .describeManifest:
                return .manifest(manifest)
            case .openPane(let id, let kind, let newState, let dir):
                self.sessionID = id
                self.paneKind = kind
                self.state = newState
                self.initialDirectory = dir
                onOpenPane?(kind, newState, dir)
                return .ok
            case .updateContext(let id, let context):
                if id == self.sessionID || self.paneKind.isEmpty {
                    self.theme = context
                }
                return .ok
            case .invokeCommand(let commandID, _, let args):
                onCommand?(commandID, args)
                return .ok
            case .closePane:
                return .ok
            case .updateGrantedScopes(let scopes):
                self.grantedScopes = Set(scopes).union(SunsetExtensionScope.baselineSet)
                return .ok
        }
    }

    private struct ConnectionBox: @unchecked Sendable {
        let connection: NSXPCConnection
    }

    private final class Receiver: NSObject, SunsetExtensionXPCChannel, @unchecked Sendable {
        weak var bridge: SunsetExtensionBridge?

        init(bridge: SunsetExtensionBridge) {
            self.bridge = bridge
        }

        func deliverHostFrame(
            _ payload: NSData,
            attachment: FileHandle?,
            withReply reply: @escaping @Sendable (NSData?, FileHandle?) -> Void
        ) {
            _ = attachment
            guard let message = try? SunsetExtensionCodec.decode(SunsetHostToExtensionMessage.self, from: payload)
            else {
                let err = try? SunsetExtensionCodec.encode(SunsetExtensionReply.error("Invalid host frame"))
                reply(err, nil)
                return
            }
            Task { @MainActor [weak bridge] in
                let response: SunsetExtensionReply
                if let bridge {
                    response = bridge.handleHostMessage(message)
                } else {
                    response = .error("Extension bridge released")
                }
                let data = try? SunsetExtensionCodec.encode(response)
                reply(data, nil)
            }
        }
    }
}

/// Extension configuration allowing Sunset to fetch the static manifest without launching a UI scene.
public final class SunsetManifestConfiguration: NSObject, AppExtensionConfiguration, @unchecked Sendable {
    private let bridge: SunsetExtensionBridge

    public init(bridge: SunsetExtensionBridge) {
        self.bridge = bridge
    }

    public func accept(connection: NSXPCConnection) -> Bool {
        bridge.accept(connection: connection)
    }
}
