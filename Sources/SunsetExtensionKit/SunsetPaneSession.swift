public import Foundation
public import Observation

/// Per-pane isolated session state owned by a single hosted ExtensionKit `"pane"` scene instance,
/// preventing multi-pane state collision when several panes share one `.appex` process.
@MainActor
@Observable
public final class SunsetPaneSession {
    public internal(set) var sessionID: UUID
    public internal(set) var paneKind: String = ""
    public internal(set) var state: [String: String] = [:]
    public internal(set) var initialDirectory: String?
    public internal(set) var theme: SunsetThemeContext
    public var onCommand: ((String, [String: String]) -> Void)?

    @ObservationIgnored private weak var bridge: SunsetExtensionBridge?

    init(bridge: SunsetExtensionBridge, sessionID: UUID = UUID(), theme: SunsetThemeContext) {
        self.bridge = bridge
        self.sessionID = sessionID
        self.theme = theme
    }

    public func send(_ request: SunsetBrokerRequest, attachment: FileHandle? = nil) async -> SunsetBrokerResponse {
        guard let bridge else { return .error("Extension bridge released") }
        return await bridge.send(request, sessionID: sessionID, attachment: attachment)
    }

    public func updateMetadata(_ metadata: SunsetPaneMetadata) {
        bridge?.updateMetadata(metadata, sessionID: sessionID)
    }

    public func persistState(_ newState: [String: String]) {
        state = newState
        bridge?.persistState(newState, sessionID: sessionID)
    }

    public func requestFocus() {
        bridge?.requestFocus(sessionID: sessionID)
    }

    public func activeTerminalDirectory() async -> String? {
        await bridge?.activeTerminalDirectory(sessionID: sessionID)
    }

    public func openFileInSunset(_ path: String, line: Int? = nil, split: Bool = true) async -> Bool {
        await bridge?.openFileInSunset(path, line: line, split: split, sessionID: sessionID) ?? false
    }
}
