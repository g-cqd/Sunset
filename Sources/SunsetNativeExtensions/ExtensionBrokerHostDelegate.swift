public import Foundation
public import SunsetExtensionKit

/// Host actions delegated from `ExtensionBroker` into Sunset's UI/workspace subsystems.
///
/// Every method is called **only after** `ExtensionBroker` has verified the peer's grant, manifest ceiling,
/// private-window filter, URL/path allowlists, and rate/size limits.
@MainActor
public protocol ExtensionBrokerHostDelegate: AnyObject {
    var forbidsExtensionsByPolicy: Bool { get }
    var extensionDataRoot: URL { get }

    func updatePaneMetadata(bundleID: String, sessionID: UUID, metadata: SunsetPaneMetadata)
    func persistPaneState(bundleID: String, sessionID: UUID, state: [String: String])
    func requestPaneFocus(bundleID: String, sessionID: UUID)
    func requestPaneClose(bundleID: String, sessionID: UUID)
    func handleBubbledKeyEvent(bundleID: String, sessionID: UUID, chord: SunsetKeyChord)

    func presentAttributedAlert(
        extensionName: String,
        title: String,
        message: String,
        buttons: [String],
        destructiveIndex: Int?
    ) async -> Int

    func openFilePanel(
        bundleID: String,
        extensionName: String,
        title: String,
        canChooseFiles: Bool,
        canChooseDirectories: Bool,
        allowsMultiple: Bool
    ) async -> [String]

    func listPanes(includePrivate: Bool) -> [SunsetPaneSummary]
    func openPane(kind: String, state: [String: String], split: Bool) -> String?
    func openFile(canonicalPath: String, line: Int?, split: Bool) -> String?
    func focusPane(paneID: String, includePrivate: Bool) -> Bool
    func closePane(paneID: String, includePrivate: Bool) -> Bool
    func activeTerminalDirectory(includePrivate: Bool) -> String?
    func listDocuments(includePrivate: Bool) -> [SunsetPaneSummary]
    func readDocument(paneID: String, includePrivate: Bool) -> String?
    func createDocument(title: String?, content: String) -> String?
    func listWebTabs(includePrivate: Bool) -> [SunsetPaneSummary]
    func postNotification(extensionName: String, title: String, body: String)
    func writeClipboard(text: String)
    func updateStatusItem(bundleID: String, text: String?, symbol: String?, tooltip: String?)

    func readTerminal(paneID: String?, maxLines: Int, includePrivate: Bool, redactNoEcho: Bool) -> String?
    func writeTerminal(paneID: String?, text: String, includePrivate: Bool) -> Bool
    func spawnTerminal(directory: String?, command: String?) -> String?
    func navigateWeb(paneID: String?, url: URL, newTab: Bool, includePrivate: Bool) -> Bool
    func createWorkspaceBookmark(bundleID: String, canonicalPath: String, readWrite: Bool) -> Data?
    func readClipboard() -> String?
    func sendToAsk(prompt: String, contextTitle: String?, workingDirectory: String?) -> Bool
}
