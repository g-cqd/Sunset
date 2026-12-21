public import Foundation

public enum SunsetBrokerRequest: Codable, Equatable, Sendable {
    case updateMetadata(sessionID: UUID, metadata: SunsetPaneMetadata)
    case persistState(sessionID: UUID, state: [String: String])
    case requestFocus(sessionID: UUID)
    case requestClose(sessionID: UUID)
    case bubbleKeyEvent(sessionID: UUID, chord: SunsetKeyChord)
    case presentAlert(title: String, message: String, buttons: [String], destructiveIndex: Int?)
    case openFilePanel(title: String, canChooseFiles: Bool, canChooseDirectories: Bool, allowsMultiple: Bool)
    case storageDirectory

    case listPanes(includePrivate: Bool)
    case openPane(kind: String, state: [String: String], split: Bool)
    case openFile(path: String, line: Int?, split: Bool)
    case focusPane(paneID: String)
    case closePane(paneID: String)
    case activeTerminalDirectory
    case listDocuments
    case readDocument(paneID: String)
    case createDocument(title: String?, content: String)
    case listWebTabs
    case postNotification(title: String, body: String)
    case writeClipboard(text: String)
    case updateStatusItem(text: String?, symbol: String?, tooltip: String?)

    case readTerminal(paneID: String?, maxLines: Int)
    case writeTerminal(paneID: String?, text: String)
    case spawnTerminal(directory: String?, command: String?)
    case navigateWeb(paneID: String?, url: String, newTab: Bool)
    case requestWorkspaceBookmark(path: String, readWrite: Bool)
    case readClipboard
    case sendToAsk(prompt: String, contextTitle: String?, workingDirectory: String?)

    /// The single capability scope required to authorize this broker request.
    public var requiredScope: SunsetExtensionScope {
        switch self {
            case .updateMetadata, .persistState, .requestFocus, .requestClose, .bubbleKeyEvent: .uiPane
            case .presentAlert, .openFilePanel: .uiDialogs
            case .storageDirectory: .storageOwn
            case .listPanes: .workspaceRead
            case .openPane, .openFile, .focusPane, .closePane: .workspaceManage
            case .activeTerminalDirectory: .terminalCwdRead
            case .listDocuments, .readDocument: .documentsRead
            case .createDocument: .documentsWrite
            case .listWebTabs: .webTabsRead
            case .postNotification: .notificationsPost
            case .writeClipboard: .clipboardWrite
            case .updateStatusItem: .statusItem
            case .readTerminal: .terminalRead
            case .writeTerminal: .terminalWrite
            case .spawnTerminal: .terminalSpawn
            case .navigateWeb: .webNavigate
            case .requestWorkspaceBookmark: .filesWorkspace
            case .readClipboard: .clipboardRead
            case .sendToAsk: .askBridge
        }
    }
}
