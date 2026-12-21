internal import AemiKernel
public import Foundation
public import Observation

/// Extension-side bridge managing XPC connections back to Sunset with per-pane session isolation,
/// identity-checked invalidation, and one-shot continuation safety.
@MainActor
@Observable
public final class SunsetExtensionBridge {
    public internal(set) var sessionID = UUID()
    public internal(set) var paneKind = ""
    public internal(set) var state: [String: String] = [:]
    public internal(set) var initialDirectory: String?
    public internal(set) var theme = SunsetThemeContext()
    public internal(set) var grantedScopes: Set<SunsetExtensionScope> = SunsetExtensionScope.baselineSet
    public var onCommand: ((String, [String: String]) -> Void)?
    public var onOpenPane: ((String, [String: String], String?) -> Void)?

    let manifest: SunsetExtensionManifest
    private var connectionsByID: [ObjectIdentifier: NSXPCConnection] = [:]
    var connectionBySession: [UUID: ObjectIdentifier] = [:]
    private var primaryConnectionID: ObjectIdentifier?

    /// Active sessions bound by Sunset `sessionID`, plus FIFO queues pairing mounted views with incoming `openPane` frames.
    var sessionsByID: [UUID: SunsetPaneSession] = [:]
    var unclaimedSessions: [SunsetPaneSession] = []
    var awaitingViewSessions: [SunsetPaneSession] = []

    public init(manifest: SunsetExtensionManifest) {
        self.manifest = manifest
    }

    /// Accepts an incoming `NSXPCConnection` from Sunset (safe from any XPC listener queue or MainActor).
    nonisolated public func accept(connection: NSXPCConnection) -> Bool {
        let connectionID = ObjectIdentifier(connection)
        let box = ConnectionBox(connection: connection)
        connection.exportedInterface = SunsetXPCInterfaces.extensionChannel()
        connection.remoteObjectInterface = SunsetXPCInterfaces.hostChannel()
        connection.exportedObject = Receiver(bridge: self, connectionID: connectionID, connectionBox: box)
        connection.invalidationHandler = { [weak self] in
            Task { @MainActor in self?.removeConnection(id: connectionID) }
        }
        connection.resume()
        Task { @MainActor in self.registerConnection(box.connection, id: connectionID) }
        return true
    }

    private func registerConnection(_ connection: NSXPCConnection, id: ObjectIdentifier) {
        if connectionsByID[id] == nil { connectionsByID[id] = connection }
        if primaryConnectionID == nil { primaryConnectionID = id }
    }

    private func removeConnection(id: ObjectIdentifier) {
        connectionsByID[id] = nil
        connectionBySession = connectionBySession.filter { $0.value != id }
        if primaryConnectionID == id { primaryConnectionID = connectionsByID.keys.first }
    }

    private func connection(for session: UUID?) -> NSXPCConnection? {
        if let session, let id = connectionBySession[session], let conn = connectionsByID[id] { return conn }
        return primaryConnectionID.flatMap { connectionsByID[$0] }
    }

    /// Sends a capability-brokered request to Sunset and awaits its typed response (guaranteed one-shot resume).
    public func send(
        _ request: SunsetBrokerRequest,
        sessionID targetSession: UUID? = nil,
        attachment: FileHandle? = nil
    ) async -> SunsetBrokerResponse {
        guard let connection = connection(for: targetSession ?? sessionID) else {
            return .error("Not connected to Sunset host")
        }
        let encoded: NSData
        do { encoded = try SunsetExtensionCodec.encode(request) } catch { return .error(error.localizedDescription) }
        return await withCheckedContinuation { continuation in
            let gate = Locked<CheckedContinuation<SunsetBrokerResponse, Never>?>(continuation)
            let finish: @Sendable (SunsetBrokerResponse) -> Void = { response in
                let pending: CheckedContinuation<SunsetBrokerResponse, Never>? = gate.withLock { slot in
                    let taken = slot
                    slot = nil
                    return taken
                }
                pending?.resume(returning: response)
            }
            let proxy =
                connection.remoteObjectProxyWithErrorHandler { error in
                    finish(.error(error.localizedDescription))
                } as? any SunsetHostXPCChannel
            guard let proxy else {
                finish(.error("Invalid Sunset host XPC proxy"))
                return
            }
            proxy.deliverExtensionFrame(encoded, attachment: attachment) { replyData, _ in
                guard let replyData,
                    let decoded = try? SunsetExtensionCodec.decode(SunsetBrokerResponse.self, from: replyData)
                else {
                    finish(.error("Malformed response from Sunset host"))
                    return
                }
                finish(decoded)
            }
        }
    }

    public func updateMetadata(_ metadata: SunsetPaneMetadata, sessionID targetSession: UUID? = nil) {
        let id = targetSession ?? sessionID
        Task { _ = await send(.updateMetadata(sessionID: id, metadata: metadata), sessionID: id) }
    }

    public func persistState(_ newState: [String: String], sessionID targetSession: UUID? = nil) {
        let id = targetSession ?? sessionID
        if targetSession == nil || targetSession == sessionID { state = newState }
        Task { _ = await send(.persistState(sessionID: id, state: newState), sessionID: id) }
    }

    public func requestFocus(sessionID targetSession: UUID? = nil) {
        let id = targetSession ?? sessionID
        Task { _ = await send(.requestFocus(sessionID: id), sessionID: id) }
    }

    public func activeTerminalDirectory(sessionID targetSession: UUID? = nil) async -> String? {
        if case .directory(let dir) = await send(.activeTerminalDirectory, sessionID: targetSession ?? sessionID) {
            return dir
        }
        return nil
    }

    public func openFileInSunset(
        _ path: String,
        line: Int? = nil,
        split: Bool = true,
        sessionID targetSession: UUID? = nil
    ) async -> Bool {
        switch await send(.openFile(path: path, line: line, split: split), sessionID: targetSession ?? sessionID) {
            case .ok, .paneOpened: true
            default: false
        }
    }

    private struct ConnectionBox: @unchecked Sendable {
        let connection: NSXPCConnection
    }

    private final class Receiver: NSObject, SunsetExtensionXPCChannel, @unchecked Sendable {
        weak var bridge: SunsetExtensionBridge?
        let connectionID: ObjectIdentifier
        let connectionBox: ConnectionBox

        init(bridge: SunsetExtensionBridge, connectionID: ObjectIdentifier, connectionBox: ConnectionBox) {
            self.bridge = bridge
            self.connectionID = connectionID
            self.connectionBox = connectionBox
        }

        func deliverHostFrame(
            _ payload: NSData,
            attachment: FileHandle?,
            withReply reply: @escaping @Sendable (NSData?, FileHandle?) -> Void
        ) {
            _ = attachment
            let decoded = try? SunsetExtensionCodec.decode(SunsetHostToExtensionMessage.self, from: payload)
            let connID = connectionID
            let box = connectionBox
            Task { @MainActor [weak bridge] in
                let response: SunsetExtensionReply
                if let decoded, let bridge {
                    bridge.registerConnection(box.connection, id: connID)
                    response = bridge.handleHostMessage(decoded, from: connID)
                } else {
                    response = .error(decoded == nil ? "Invalid host frame" : "Extension bridge released")
                }
                reply(try? SunsetExtensionCodec.encode(response), nil)
            }
        }
    }
}
