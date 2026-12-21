public import Foundation

public enum SunsetBrokerResponse: Codable, Equatable, Sendable {
    case ok
    case denied(scope: SunsetExtensionScope, reason: String)
    case error(String)
    case alertResult(buttonIndex: Int)
    case paths([String])
    case storagePath(String)
    case panes([SunsetPaneSummary])
    case paneOpened(paneID: String)
    case directory(String?)
    case text(String?)
    case bookmark(Data)
}
