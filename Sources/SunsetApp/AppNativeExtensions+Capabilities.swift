import AppKit
import Foundation
import MarkdownLookKit
import SunsetCore
import SunsetDocuments
import SunsetExtensionKit
import SunsetMarkdown
import SunsetPane
import SunsetShellModel
import SunsetStorage
import SunsetTerminalModel
import SunsetWeb

extension AppNativeExtensions {
    func activeTerminalDirectory(includePrivate: Bool) -> String? {
        for entry in TabRegistry.shared.allWindows() {
            if entry.tabs.isPrivateWindow && !includePrivate { continue }
            if let dir = entry.tabs.selectedTerminal?.directory, !dir.isEmpty { return dir }
            for item in entry.tabs.workspace.items {
                for paneID in item.panes {
                    if let term = entry.tabs.content(paneID) as? TerminalModel,
                        let dir = term.directory, !dir.isEmpty
                    {
                        return dir
                    }
                }
            }
        }
        return nil
    }

    func listDocuments(includePrivate: Bool) -> [SunsetPaneSummary] {
        listPanes(includePrivate: includePrivate).filter { $0.kind == DocumentContent.kind }
    }

    func readDocument(paneID: String, includePrivate: Bool) -> String? {
        guard let id = PaneID(uuidString: paneID) else { return nil }
        for entry in TabRegistry.shared.allWindows() {
            if entry.tabs.isPrivateWindow && !includePrivate { continue }
            if let doc = entry.tabs.content(id) as? DocumentContent { return doc.document.source.text }
        }
        return nil
    }

    func createDocument(title: String?, content: String) -> String? {
        _ = title
        guard let tabs = activeTabs else { return nil }
        tabs.newDocument()
        if let doc = tabs.selectedContent as? DocumentContent, !content.isEmpty {
            let range = NSRange(location: 0, length: doc.document.source.storage.length)
            doc.document.source.storage.replaceCharacters(in: range, with: content)
        }
        return tabs.shownPane?.uuidString
    }

    func listWebTabs(includePrivate: Bool) -> [SunsetPaneSummary] {
        listPanes(includePrivate: includePrivate).filter { $0.kind == WebContent.kind }
    }

    func postNotification(extensionName: String, title: String, body: String) {
        _ = (extensionName, title, body)
        NSSound.beep()
    }

    func writeClipboard(text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func updateStatusItem(bundleID: String, text: String?, symbol: String?, tooltip: String?) {
        statusItems[bundleID] =
            (text == nil && symbol == nil)
            ? nil : StatusItem(bundleID: bundleID, text: text, symbol: symbol, tooltip: tooltip)
    }

    func readTerminal(paneID: String?, maxLines: Int, includePrivate: Bool, redactNoEcho: Bool) -> String? {
        guard let terminal = resolveTerminal(paneID: paneID, includePrivate: includePrivate) else { return nil }
        if redactNoEcho && terminal.safety.asksSecret { return "" }
        guard let screen = terminal.lastScreen else { return "" }
        let start = max(screen.scrollbackCount - min(maxLines, screen.scrollbackCount), 0)
        var out: [String] = []
        out.reserveCapacity((screen.scrollbackCount - start) + screen.rows)
        for line in start ..< screen.scrollbackCount { out.append(screen.scrollbackText(line: line)) }
        for row in 0 ..< screen.rows { out.append(screen.text(row: row)) }
        while out.last?.isEmpty == true { out.removeLast() }
        return out.joined(separator: "\n")
    }

    func writeTerminal(paneID: String?, text: String, includePrivate: Bool) -> Bool {
        guard let terminal = resolveTerminal(paneID: paneID, includePrivate: includePrivate) else { return false }
        terminal.send(.text(text))
        return true
    }

    func spawnTerminal(directory: String?, command: String?) -> String? {
        guard let tabs = activeTabs else { return nil }
        tabs.newTab(PaneDescriptor.terminal(directory: directory))
        if let command, !command.isEmpty, let term = tabs.selectedTerminal {
            term.send(.text(command.hasSuffix("\n") ? command : command + "\n"))
        }
        return tabs.shownPane?.uuidString
    }

    func navigateWeb(paneID: String?, url: URL, newTab: Bool, includePrivate: Bool) -> Bool {
        if !newTab, let paneID, let id = PaneID(uuidString: paneID) {
            for entry in TabRegistry.shared.allWindows() {
                if entry.tabs.isPrivateWindow && !includePrivate { continue }
                if let page = entry.tabs.content(id) as? WebContent {
                    if page.isPrivate && !includePrivate { return false }
                    page.load(url)
                    return true
                }
            }
        }
        AppActions.shared.open(pages: [url])
        return true
    }

    func createWorkspaceBookmark(bundleID: String, canonicalPath: String, readWrite: Bool) -> Data? {
        // Hard block: never mint bookmarks inside Sunset's own private storage/vault directory.
        let sunsetRoot = URL(filePath: StoragePlaces.current.directory).standardizedFileURL.resolvingSymlinksInPath()
            .path
        if canonicalPath == sunsetRoot || canonicalPath.hasPrefix(sunsetRoot + "/") {
            return nil
        }
        // Only authorize paths contained within an open non-private Sunset workspace folder or a path picked for THIS extension.
        let authorizedRoots = authorizedWorkspaceRoots(for: bundleID)
        guard authorizedRoots.contains(where: { canonicalPath == $0 || canonicalPath.hasPrefix($0 + "/") }) else {
            return nil
        }
        let options: URL.BookmarkCreationOptions =
            readWrite ? [.withSecurityScope] : [.withSecurityScope, .securityScopeAllowOnlyReadAccess]
        return try? URL(filePath: canonicalPath)
            .bookmarkData(
                options: options,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
    }

    private func authorizedWorkspaceRoots(for bundleID: String) -> Set<String> {
        var roots = userPickedPathsByBundle[bundleID] ?? []
        for entry in TabRegistry.shared.allWindows() where !entry.tabs.isPrivateWindow {
            for paneID in entry.tabs.workspace.items.flatMap(\.panes) {
                guard let content = entry.tabs.content(paneID) else { continue }
                if let dir = (content as? TerminalModel)?.directory, !dir.isEmpty {
                    roots.insert(URL(filePath: dir).standardizedFileURL.resolvingSymlinksInPath().path)
                } else if let doc = content as? DocumentContent, let file = doc.file {
                    roots.insert(file.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath().path)
                } else if let fileView = content as? FileViewContent {
                    roots.insert(
                        fileView.url.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath().path
                    )
                }
            }
        }
        return roots
    }

    func readClipboard() -> String? { NSPasteboard.general.string(forType: .string) }

    func sendToAsk(prompt: String, contextTitle: String?, workingDirectory: String?) -> Bool {
        // Persist the context payload to a private 0600 file rather than clobbering the user's clipboard.
        let dir = URL(filePath: NSTemporaryDirectory(), directoryHint: .isDirectory)
            .appendingPathComponent("sunset-ask-handoff", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        let header = contextTitle.map { "[\($0)]\n" } ?? ""
        let file = dir.appendingPathComponent("\(UUID().uuidString).md")
        guard (try? (header + prompt).write(to: file, atomically: true, encoding: .utf8)) != nil else {
            return false
        }
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        return spawnTerminal(directory: workingDirectory, command: nil) != nil
    }

    private func resolveTerminal(paneID: String?, includePrivate: Bool) -> TerminalModel? {
        let windows = TabRegistry.shared.allWindows()
        if let paneID, let id = PaneID(uuidString: paneID) {
            for entry in windows where includePrivate || !entry.tabs.isPrivateWindow {
                if let term = entry.tabs.content(id) as? TerminalModel { return term }
            }
            return nil
        }
        for entry in windows where includePrivate || !entry.tabs.isPrivateWindow {
            if let term = entry.tabs.selectedTerminal { return term }
        }
        return nil
    }
}
