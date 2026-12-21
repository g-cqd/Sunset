/// User consent policy for the high-privilege `terminal.write` scope.
public enum TerminalWritePolicy: String, Codable, CaseIterable, Equatable, Sendable {
    case alwaysAsk = "always-ask"
    case oncePerSession = "once-per-session"
    case allow = "allow"

    public var label: String {
        switch self {
            case .alwaysAsk: "Ask every time"
            case .oncePerSession: "Ask once per session"
            case .allow: "Always allow"
        }
    }
}
