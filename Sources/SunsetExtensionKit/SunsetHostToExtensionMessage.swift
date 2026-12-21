public import Foundation

public enum SunsetHostToExtensionMessage: Codable, Equatable, Sendable {
    case describeManifest
    case openPane(sessionID: UUID, kind: String, state: [String: String], initialDirectory: String?)
    case updateContext(sessionID: UUID, context: SunsetThemeContext)
    case invokeCommand(commandID: String, sessionID: UUID?, arguments: [String: String])
    case closePane(sessionID: UUID)
    case updateGrantedScopes([SunsetExtensionScope])
}
