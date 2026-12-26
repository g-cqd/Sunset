import AppKit
import Foundation
import MarkdownLookKit
import SunsetAppCore
import SunsetConfig
import SunsetCore
import SunsetDocuments
import SunsetExtensionKit
import SunsetMarkdown
import SunsetNativeExtensions
import SunsetPane
import SunsetShell
import SunsetShellModel
import SunsetStorage
import SunsetTerminalModel
import SunsetWeb

extension AppNativeExtensions: ExtensionBrokerHostDelegate {
    var forbidsExtensionsByPolicy: Bool {
        ManagedPolicy.current.forbidsExtensions
    }

    var extensionDataRoot: URL {
        URL(filePath: StoragePlaces.current.directory).appendingPathComponent("ExtensionData", isDirectory: true)
    }

    func updatePaneMetadata(bundleID: String, sessionID: UUID, metadata: SunsetPaneMetadata) {
        guard let pane = livePanes[sessionID]?.value, pane.bundleID == bundleID else { return }
        pane.applyMetadata(metadata)
    }

    func persistPaneState(bundleID: String, sessionID: UUID, state: [String: String]) {
        guard let pane = livePanes[sessionID]?.value, pane.bundleID == bundleID else { return }
        pane.applyPersistedState(state)
    }

    func requestPaneFocus(bundleID: String, sessionID: UUID) {
        guard let pane = livePanes[sessionID]?.value, pane.bundleID == bundleID else { return }
        pane.onFocusRequest()
    }

    func requestPaneClose(bundleID: String, sessionID: UUID) {
        guard let pane = livePanes[sessionID]?.value, pane.bundleID == bundleID else { return }
        for entry in TabRegistry.shared.allWindows() {
            for item in entry.tabs.workspace.items {
                for paneID in item.panes where entry.tabs.content(paneID) === pane {
                    entry.tabs.close(pane: paneID)
                    return
                }
            }
        }
    }

    func handleBubbledKeyEvent(bundleID: String, sessionID: UUID, chord: SunsetKeyChord) {
        guard let pane = livePanes[sessionID]?.value, pane.bundleID == bundleID else { return }
        _ = pane
        guard chord.command, !chord.option, !chord.control else { return }
        switch (chord.characters.lowercased(), chord.shift) {
            case ("t", false): AppCommandRunner.run(.newTab)
            case ("t", true): AppCommandRunner.run(.newTabOfKind)
            case ("w", false): AppCommandRunner.run(.closeTab)
            case ("l", false): AppCommandRunner.run(.commandBar)
            case (",", false): AppCommandRunner.run(.settings)
            case ("d", false): AppCommandRunner.run(.splitRight)
            case ("d", true): AppCommandRunner.run(.splitDown)
            default: break
        }
    }

    func presentAttributedAlert(
        extensionName: String,
        title: String,
        message: String,
        buttons: [String],
        destructiveIndex: Int?
    ) async -> Int {
        let alert = NSAlert()
        alert.messageText = "\(extensionName): \(title)"
        alert.informativeText = message
        alert.alertStyle = destructiveIndex != nil ? .warning : .informational
        for (idx, label) in buttons.enumerated() {
            let button = alert.addButton(withTitle: label)
            if idx == destructiveIndex { button.hasDestructiveAction = true }
        }
        let response: NSApplication.ModalResponse
        if let window = TabRegistry.shared.actingWindow ?? NSApp.keyWindow {
            response = await alert.beginSheetModal(for: window)
        } else {
            response = alert.runModal()
        }
        return max(0, response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue)
    }

    func openFilePanel(
        bundleID: String,
        extensionName: String,
        title: String,
        canChooseFiles: Bool,
        canChooseDirectories: Bool,
        allowsMultiple: Bool
    ) async -> [String] {
        let panel = NSOpenPanel()
        panel.title = "\(extensionName) — \(title)"
        panel.canChooseFiles = canChooseFiles
        panel.canChooseDirectories = canChooseDirectories
        panel.allowsMultipleSelection = allowsMultiple
        let response: NSApplication.ModalResponse
        if let window = TabRegistry.shared.actingWindow ?? NSApp.keyWindow {
            response = await panel.beginSheetModal(for: window)
        } else {
            response = panel.runModal()
        }
        guard response == .OK else { return [] }
        let paths = panel.urls.map { $0.standardizedFileURL.resolvingSymlinksInPath().path }
        userPickedPathsByBundle[bundleID, default: []].formUnion(paths)
        return paths
    }

    func listPanes(includePrivate: Bool) -> [SunsetPaneSummary] {
        TabRegistry.shared.allWindows()
            .flatMap { entry -> [SunsetPaneSummary] in
                if entry.tabs.isPrivateWindow && !includePrivate { return [] }
                let spaceName = entry.tabs.space.space.name
                return entry.tabs.workspace.items.flatMap(\.panes)
                    .compactMap { paneID -> SunsetPaneSummary? in
                        guard let content = entry.tabs.content(paneID) else { return nil }
                        let isPrivate = entry.tabs.isPrivateWindow || (content as? WebContent)?.isPrivate == true
                        if isPrivate && !includePrivate { return nil }
                        return SunsetPaneSummary(
                            paneID: paneID.uuidString,
                            spaceName: spaceName,
                            kind: content.descriptor.kind,
                            title: content.title,
                            detail: content.detail,
                            directory: (content as? TerminalModel)?.directory,
                            url: (content as? WebContent)?.url?.absoluteString,
                            isSelected: entry.tabs.shownPane == paneID,
                            isPrivate: isPrivate
                        )
                    }
            }
    }

    func openPane(kind: String, state: [String: String], split: Bool) -> String? {
        openDescriptor(PaneDescriptor(kind: kind, state: state), split: split)
    }

    func openFile(canonicalPath: String, line: Int?, split: Bool) -> String? {
        _ = line
        return openDescriptor(PaneDescriptor.forFile(canonicalPath), split: split)
    }

    func focusPane(paneID: String, includePrivate: Bool) -> Bool {
        guard let match = resolveVisiblePane(paneID: paneID, includePrivate: includePrivate) else { return false }
        for item in match.tabs.workspace.items where item.panes.contains(match.id) {
            match.tabs.select(item: item.id)
            match.tabs.focus(match.id)
            match.window.makeKeyAndOrderFront(nil)
            return true
        }
        return false
    }

    func closePane(paneID: String, includePrivate: Bool) -> Bool {
        guard let match = resolveVisiblePane(paneID: paneID, includePrivate: includePrivate) else { return false }
        match.tabs.close(pane: match.id)
        return true
    }

    private func resolveVisiblePane(
        paneID: String,
        includePrivate: Bool
    ) -> (tabs: TabsModel, window: NSWindow, id: PaneID)? {
        guard let id = PaneID(uuidString: paneID) else { return nil }
        for entry in TabRegistry.shared.allWindows() where includePrivate || !entry.tabs.isPrivateWindow {
            guard let content = entry.tabs.content(id) else { continue }
            if !includePrivate, (content as? WebContent)?.isPrivate == true { return nil }
            return (entry.tabs, entry.window, id)
        }
        return nil
    }

    var activeTabs: TabsModel? {
        TabRegistry.shared.tabs(for: TabRegistry.shared.actingWindow) ?? TabRegistry.shared.allWindows().first?.tabs
    }

    private func openDescriptor(_ descriptor: PaneDescriptor, split: Bool) -> String? {
        guard let tabs = activeTabs else { return nil }
        if split, let opener = tabs.selectedContent {
            let made = PaneContentKinds.make(descriptor, profile: PaneContentKinds.profile(of: tabs)) {
                SessionStore.shared.scheduleSave()
            }
            tabs.split(.right, with: made, beside: opener)
        } else {
            tabs.newTab(descriptor)
        }
        return tabs.shownPane?.uuidString
    }
}
