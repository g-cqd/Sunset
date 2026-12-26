import Foundation
import SunsetExtensionKit
import SunsetNativeExtensions

@MainActor
final class MockBrokerHost: ExtensionBrokerHostDelegate {
    var forbidsExtensionsByPolicy = false
    let extensionDataRoot: URL
    var alertAnswer = 1
    var lastAlertExtension: String?
    var terminalWritten: [String] = []
    var navigatedURLs: [URL] = []
    var openedFiles: [String] = []
    var notificationsPosted = 0
    var samplePanes: [SunsetPaneSummary] = [
        SunsetPaneSummary(paneID: "pub-1", spaceName: "Main", kind: "terminal", title: "zsh", isPrivate: false),
        SunsetPaneSummary(paneID: "priv-1", spaceName: "Private", kind: "web", title: "Bank", isPrivate: true)
    ]

    var lastFocusedIncludePrivate: Bool?
    var lastClosedIncludePrivate: Bool?
    var lastMetadata: SunsetPaneMetadata?
    var lastAlertButtons: [String] = []
    var lastReadTerminalMaxLines: Int?
    var lastReadTerminalRedact: Bool?
    var bookmarkResult: Data? = Data("bm".utf8)
    var sampleDocuments: [SunsetPaneSummary] = [
        SunsetPaneSummary(paneID: "doc-pub", spaceName: "Main", kind: "document", title: "Notes", isPrivate: false),
        SunsetPaneSummary(paneID: "doc-priv", spaceName: "Private", kind: "document", title: "Secret", isPrivate: true)
    ]

    init(root: URL) {
        self.extensionDataRoot = root
    }

    func updatePaneMetadata(bundleID: String, sessionID: UUID, metadata: SunsetPaneMetadata) {
        lastMetadata = metadata
    }
    func persistPaneState(bundleID: String, sessionID: UUID, state: [String: String]) {}
    func requestPaneFocus(bundleID: String, sessionID: UUID) {}
    func requestPaneClose(bundleID: String, sessionID: UUID) {}
    func handleBubbledKeyEvent(bundleID: String, sessionID: UUID, chord: SunsetKeyChord) {}

    var lastBookmarkBundleID: String?
    var pickedPathsByBundle: [String: Set<String>] = [:]
    var alertContinuation: CheckedContinuation<Int, Never>?
    var suspendAlerts = false

    func presentAttributedAlert(
        extensionName: String,
        title: String,
        message: String,
        buttons: [String],
        destructiveIndex: Int?
    ) async -> Int {
        lastAlertExtension = extensionName
        lastAlertButtons = buttons
        if suspendAlerts {
            return await withCheckedContinuation { cont in
                self.alertContinuation = cont
            }
        }
        return alertAnswer
    }

    func openFilePanel(
        bundleID: String,
        extensionName: String,
        title: String,
        canChooseFiles: Bool,
        canChooseDirectories: Bool,
        allowsMultiple: Bool
    ) async -> [String] {
        let picked = ["/tmp/picked-\(bundleID)"]
        pickedPathsByBundle[bundleID, default: []].formUnion(picked)
        return picked
    }

    func listPanes(includePrivate: Bool) -> [SunsetPaneSummary] {
        includePrivate ? samplePanes : samplePanes.filter { !$0.isPrivate }
    }

    func openPane(kind: String, state: [String: String], split: Bool) -> String? {
        "new-pane"
    }
    func openFile(canonicalPath: String, line: Int?, split: Bool) -> String? {
        openedFiles.append(canonicalPath)
        return "file-pane"
    }
    func focusPane(paneID: String, includePrivate: Bool) -> Bool {
        lastFocusedIncludePrivate = includePrivate
        return true
    }
    func closePane(paneID: String, includePrivate: Bool) -> Bool {
        lastClosedIncludePrivate = includePrivate
        return true
    }
    func activeTerminalDirectory(includePrivate: Bool) -> String? {
        "/Users/gc/Developer"
    }
    func listDocuments(includePrivate: Bool) -> [SunsetPaneSummary] {
        includePrivate ? sampleDocuments : sampleDocuments.filter { !$0.isPrivate }
    }
    func readDocument(paneID: String, includePrivate: Bool) -> String? {
        "doc text"
    }
    func createDocument(title: String?, content: String) -> String? {
        "doc-1"
    }
    func listWebTabs(includePrivate: Bool) -> [SunsetPaneSummary] {
        includePrivate ? samplePanes : samplePanes.filter { !$0.isPrivate }
    }
    func postNotification(extensionName: String, title: String, body: String) {
        notificationsPosted += 1
    }
    func writeClipboard(text: String) {}
    func updateStatusItem(bundleID: String, text: String?, symbol: String?, tooltip: String?) {}
    func readTerminal(paneID: String?, maxLines: Int, includePrivate: Bool, redactNoEcho: Bool) -> String? {
        lastReadTerminalMaxLines = maxLines
        lastReadTerminalRedact = redactNoEcho
        return redactNoEcho ? "redacted-ok" : "raw"
    }
    func writeTerminal(paneID: String?, text: String, includePrivate: Bool) -> Bool {
        terminalWritten.append(text)
        return true
    }
    func spawnTerminal(directory: String?, command: String?) -> String? {
        "term-2"
    }
    func navigateWeb(paneID: String?, url: URL, newTab: Bool, includePrivate: Bool) -> Bool {
        navigatedURLs.append(url)
        return true
    }
    func createWorkspaceBookmark(bundleID: String, canonicalPath: String, readWrite: Bool) -> Data? {
        lastBookmarkBundleID = bundleID
        if !pickedPathsByBundle.isEmpty {
            let allowed = pickedPathsByBundle[bundleID] ?? []
            return allowed.contains(canonicalPath) ? Data("bm-\(bundleID)".utf8) : nil
        }
        return bookmarkResult
    }
    func readClipboard() -> String? {
        "clip"
    }
    func sendToAsk(prompt: String, contextTitle: String?, workingDirectory: String?) -> Bool {
        true
    }
}
