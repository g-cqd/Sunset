public import Foundation

public struct SunsetRGBA: Codable, Equatable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

public struct SunsetThemeContext: Codable, Equatable, Sendable {
    public var isDark: Bool
    public var accent: SunsetRGBA
    public var surface: SunsetRGBA
    public var topInset: Double
    public var focused: Bool
    public var visible: Bool
    public var isPrivateWindow: Bool

    public init(
        isDark: Bool = true,
        accent: SunsetRGBA = SunsetRGBA(red: 0.95, green: 0.55, blue: 0.25),
        surface: SunsetRGBA = SunsetRGBA(red: 0.10, green: 0.10, blue: 0.11),
        topInset: Double = 0,
        focused: Bool = true,
        visible: Bool = true,
        isPrivateWindow: Bool = false
    ) {
        self.isDark = isDark
        self.accent = accent
        self.surface = surface
        self.topInset = topInset
        self.focused = focused
        self.visible = visible
        self.isPrivateWindow = isPrivateWindow
    }
}

public struct SunsetPaneMetadata: Codable, Equatable, Sendable {
    public var title: String
    public var detail: String?
    public var symbol: String
    public var progress: Double?
    public var isEdited: Bool
    public var closeWarning: String?
    public var searchTerms: [String]
    public var activeDirectory: String?

    public init(
        title: String,
        detail: String? = nil,
        symbol: String = "puzzlepiece.extension",
        progress: Double? = nil,
        isEdited: Bool = false,
        closeWarning: String? = nil,
        searchTerms: [String] = [],
        activeDirectory: String? = nil
    ) {
        self.title = title
        self.detail = detail
        self.symbol = symbol
        self.progress = progress
        self.isEdited = isEdited
        self.closeWarning = closeWarning
        self.searchTerms = searchTerms
        self.activeDirectory = activeDirectory
    }
}

public struct SunsetKeyChord: Codable, Equatable, Sendable {
    public var characters: String
    public var keyCode: UInt16
    public var command: Bool
    public var shift: Bool
    public var option: Bool
    public var control: Bool

    public init(
        characters: String,
        keyCode: UInt16 = 0,
        command: Bool = false,
        shift: Bool = false,
        option: Bool = false,
        control: Bool = false
    ) {
        self.characters = characters
        self.keyCode = keyCode
        self.command = command
        self.shift = shift
        self.option = option
        self.control = control
    }
}

public struct SunsetPaneSummary: Codable, Equatable, Sendable {
    public var paneID: String
    public var spaceName: String
    public var kind: String
    public var title: String
    public var detail: String?
    public var directory: String?
    public var url: String?
    public var isSelected: Bool
    public var isPrivate: Bool

    public init(
        paneID: String,
        spaceName: String,
        kind: String,
        title: String,
        detail: String? = nil,
        directory: String? = nil,
        url: String? = nil,
        isSelected: Bool = false,
        isPrivate: Bool = false
    ) {
        self.paneID = paneID
        self.spaceName = spaceName
        self.kind = kind
        self.title = title
        self.detail = detail
        self.directory = directory
        self.url = url
        self.isSelected = isSelected
        self.isPrivate = isPrivate
    }
}

public enum SunsetHostToExtensionMessage: Codable, Equatable, Sendable {
    case describeManifest
    case openPane(sessionID: UUID, kind: String, state: [String: String], initialDirectory: String?)
    case updateContext(sessionID: UUID, context: SunsetThemeContext)
    case invokeCommand(commandID: String, sessionID: UUID?, arguments: [String: String])
    case closePane(sessionID: UUID)
    case updateGrantedScopes([SunsetExtensionScope])
}

public enum SunsetExtensionReply: Codable, Equatable, Sendable {
    case ok
    case manifest(SunsetExtensionManifest)
    case error(String)
}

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
