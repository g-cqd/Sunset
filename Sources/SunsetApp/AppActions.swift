import AppKit
import SunsetAppCore
import SunsetConfig
import SunsetHost
import SunsetMarkdown
import SunsetPane
import SunsetShell
import SunsetWeb
import SwiftUI

/// What the menu and the sidebar do that needs the SwiftUI environment (opening a window): the scene hands them over once it has them.
@MainActor
final class AppActions {
    static let shared = AppActions()

    /// Opens a new terminal window (which joins the key window's tab group when the system tabs are on).
    var openTerminalWindow: () -> Void = {} { didSet { opens = true } }
    /// Whether anything can open a window yet: the menus say how until a window has (`opensWindows(with:)`).
    private var opens = false

    /// How a window is opened while none has been: said by the menus, which exist before any window, so that New Window,
    /// New Tab, the settings and a file opened from the Finder still get one in a Sunset that started with none.
    func opensWindows(with open: @escaping () -> Void) {
        if !opens { openTerminalWindow = open }
    }

    /// The window a new tab is to join, set while the new window is being made (system tabs): `NSWindow.tabbingMode` only takes effect for a window that is
    /// not yet on screen, and SwiftUI shows it first, so the new window is added to the parent's group explicitly (`addTabbedWindow(_:ordered:)`).
    var tabParent: NSWindow?
    /// How many windows that are about to appear are to join `tabParent` (one for a new tab; several when tabs are spread into windows).
    var joinsRemaining = 0
    /// Contents that run already and are waiting for a window to show them (the presentation changed from one window of tabs to a window each).
    var handoff: [any PaneContent] = []
    /// Files asked to be opened before any window was there (Sunset started by opening them): the first window opens them.
    var pendingFiles: [String] = []
    /// Links to pages asked for before a window was there.
    var pendingPages: [URL] = []
    /// The next window to appear is a private one (File > New Private Window).
    var pendingPrivateWindow = false
    /// The next window opens showing the settings (Cmd-, with no window open).
    var pendingSettings = false
    /// The next window shows these tabs of this Space (tabs dragged out of a window, or dropped with Option).
    var pendingWindowTabs: (space: SpaceModel, items: [Workspace.ItemID])?

    /// Opens a new window of `space` showing `items`, the last selected.
    func openInNewWindow(_ items: [Workspace.ItemID], of space: SpaceModel) {
        guard !items.isEmpty else { return }
        pendingWindowTabs = (space, items)
        openTerminalWindow()
    }

    /// Asks which kind of tab to make (Shift-Cmd-T): the command bar with the kinds that are on.
    func chooseKind() {
        guard let tabs = TabRegistry.shared.tabs(for: TabRegistry.shared.actingWindow) else { return }
        tabs.bar = CommandBar(purpose: .newTab)
    }

    /// A new tab in the way the configuration shows tabs: a tab of the window with the built-in bar, a new window that joins
    /// the group with system tabs, a plain window with none. `kind` asks for one; else `tabs.newTab` decides: the focused
    /// tab's kind by default (a page makes a new empty page, private if it is; a document a new document; anything else a
    /// terminal), or always one kind.
    func newTab(kind: PaneDescriptor? = nil) {
        let tabs = TabRegistry.shared.tabs(for: TabRegistry.shared.actingWindow)
        var wanted = kind
        if kind == nil {
            let setting = AppConfiguration.shared.configuration.tabs.newTab
            switch NewTabKind.resolve(setting, focused: Self.kind(of: tabs?.selectedContent)) {
                case .page(let isPrivate):
                    wanted = isPrivate ? PaneContentKinds.newPrivatePage : PaneContentKinds.newPage
                case .document:
                    if let tabs, tabs.scopes.documents {
                        tabs.newDocument()
                        return
                    }
                case .terminal, .other:
                    break
            }
        }
        if AppConfiguration.shared.presentation.hostsTabsInWindow, let tabs {
            tabs.newTab(wanted)
        } else if let wanted, wanted.kind != PaneDescriptor.terminalKind {
            // A window of its own: a page waits for it as content handed over, inheriting the acting window's profile.
            let profile = tabs.map(PaneContentKinds.profile(of:)) ?? nil
            let page = PaneContentKinds.make(wanted, profile: profile) { SessionStore.shared.scheduleSave() }
            // A new empty page in a window of its own: its address is asked for there (this action's to ask).
            if let made = page as? WebContent, made.isBlankPage { made.wantsAddress = true }
            handoff.append(page)
            tabParent = AppConfiguration.shared.presentation.usesSystemTabbing ? TabRegistry.shared.actingWindow : nil
            joinsRemaining = tabParent == nil ? 0 : 1
            openTerminalWindow()
        } else {
            tabParent = AppConfiguration.shared.presentation.usesSystemTabbing ? TabRegistry.shared.actingWindow : nil
            joinsRemaining = tabParent == nil ? 0 : 1
            openTerminalWindow()
        }
    }

    /// The kind of a tab's content, for what Command-T makes.
    private static func kind(of content: (any PaneContent)?) -> NewTabKind? {
        guard let content else { return nil }
        if let page = content as? WebContent { return .page(isPrivate: page.isPrivate) }
        switch content.descriptor.kind {
            case DocumentContent.kind:
                return .document
            case PaneDescriptor.terminalKind:
                return .terminal
            default:
                return .other
        }
    }

    /// A terminal window has appeared: if a tab was asked for, it joins the parent's group and becomes the selected tab.
    func joinPendingTab(_ window: NSWindow) {
        guard let parent = tabParent, joinsRemaining > 0, parent !== window, parent.isVisible else { return }
        joinsRemaining -= 1
        if joinsRemaining == 0 { tabParent = nil }
        parent.addTabbedWindow(window, ordered: .above)
        window.makeKeyAndOrderFront(nil)
        ChromeView.syncTabBar(of: window, presentation: AppConfiguration.shared.presentation)
    }

    private var keyTabs: TabsModel? {
        TabRegistry.shared.tabs(for: TabRegistry.shared.actingWindow)
    }

    /// The window that acts, when it shows one of the app's Spaces (not a private window, not a window that is one tab).
    var spaceTabs: TabsModel? {
        keyTabs.flatMap { AppSpaces.all.contains($0.space) ? $0 : nil }
    }

    /// Closes the current tab: the tab of the built-in bar, or the window (which is the tab) with system tabs.
    func closeTab() {
        // A pop-up or peek is one page: ⌘W closes its window, not the window of tabs behind it (the owner, 2026-12-07).
        if let window = Self.keyPopupWindow() {
            window.performClose(nil)
        } else if let tabs = keyTabs, let pane = tabs.shownPane, tabs.peek(over: pane) != nil {
            // ⌘W closes a peek before the tab under it, smoothly.
            withAnimation(Design.Peek.dismissAnimation) { tabs.closePeek(over: pane, stopImmediately: false) }
        } else if let tabs = keyTabs {
            tabs.closeSelected()
        } else {
            TabRegistry.shared.actingWindow?.performClose(nil)
        }
    }

    /// Every tab of the key window's Space but the one it shows (⌥⌘W, as Safari's).
    func closeOtherTabs() {
        guard let tabs = keyTabs, let shown = tabs.shownItem else { return }
        tabs.closeOthers(than: shown.id)
    }

    func closeWindow() {
        (Self.keyPopupWindow() ?? TabRegistry.shared.actingWindow)?.performClose(nil)
    }

    /// The key window when it is a pop-up's or a peek's.
    static func keyPopupWindow(key: NSWindow? = NSApp.keyWindow, popups: PopupWindowStore = .shared) -> NSWindow? {
        popups.popup(in: key)?.window
    }

    /// Renames what the key window shows: in place when the sidebar is docked, with the dialog otherwise (the built-in bar's rows are small).
    func renameTab() {
        guard let tabs = keyTabs else { return }
        if AppConfiguration.shared.configuration.sidebarDocked {
            if let entry = tabs.workspace.selectedEntry {
                tabs.renamingRow = .node(entry)
            } else if let item = tabs.workspace.selectedID {
                tabs.renamingRow = .tab(item)
            }
        } else if let item = tabs.workspace.selectedID {
            tabs.beginRename(item: item)
        }
    }

    /// ⌘L: the command bar of the key window (searching its tabs).
    func toggleCommandBar() {
        keyTabs?.toggleBar()
    }

    /// ⌘+ and ⌘−: the font of the key window one point bigger or smaller, ⌘0 back to the configured size. Not written to the file.
    /// Cmd-+ and Cmd--: the focused page's (or active peek's) zoom, else the terminal's font.
    func zoomFont(by points: Double) {
        guard let tabs = keyTabs else { return }
        if let page = tabs.actingContent as? WebContent { return page.zoom(by: points > 0 ? 1 : -1) }
        if let document = frontDocument { return document.zoom(by: points > 0 ? 1 : -1) }
        tabs.fontZoom.step(by: points, base: AppConfiguration.shared.configuration.font.size)
    }

    func resetFontZoom() {
        if let page = keyTabs?.actingContent as? WebContent { return page.resetZoom() }
        if let document = frontDocument { return document.resetZoom() }
        keyTabs?.fontZoom.reset()
    }

    // MARK: Splits (the panes of the key window's selected tab)

    /// A new pane beside the focused one, on `edge`: of the kind `tabs.newSplit` says (a terminal by default).
    func split(_ edge: PaneEdge) {
        guard let tabs = keyTabs else { return }
        let setting = AppConfiguration.shared.configuration.tabs.newSplit
        switch NewTabKind.resolve(setting, focused: Self.kind(of: tabs.selectedContent)) {
            case .page(let isPrivate):
                tabs.newSplit(edge, isPrivate ? PaneContentKinds.newPrivatePage : PaneContentKinds.newPage)
            case .document where tabs.scopes.documents:
                tabs.newSplit(edge, tabs.shelf.create().map { PaneDescriptor.document(stored: $0) })
            case .document, .terminal, .other: tabs.newSplit(edge)
        }
    }

    func focusNextPane() {
        keyTabs?.focusNextPane()
    }
    func focusPreviousPane() {
        keyTabs?.focusPreviousPane()
    }

    /// The focused pane of a split leaves it, to a tab of its own.
    func moveFocusedPaneToTab() {
        // A kept entry's too ("separate any tabs from split tabs anywhere").
        if let tabs = keyTabs, let pane = tabs.shownPane { tabs.separate(pane: pane) }
    }

    func selectNextTab() {
        if AppConfiguration.shared.presentation.hostsTabsInWindow, let tabs = keyTabs {
            tabs.selectNext()
        } else {
            NSApp.sendAction(#selector(NSWindow.selectNextTab(_:)), to: nil, from: nil)
        }
    }

    func selectPreviousTab() {
        if AppConfiguration.shared.presentation.hostsTabsInWindow, let tabs = keyTabs {
            tabs.selectPrevious()
        } else {
            NSApp.sendAction(#selector(NSWindow.selectPreviousTab(_:)), to: nil, from: nil)
        }
    }

    /// The nth tab (counting from 1; 9 means the last, as in browsers).
    func selectTab(number: Int) {
        if AppConfiguration.shared.presentation.hostsTabsInWindow, let tabs = keyTabs {
            tabs.select(index: number == 9 ? tabs.workspace.count - 1 : number - 1)
        } else if let group = TabRegistry.shared.actingWindow?.tabGroup {
            let index = number == 9 ? group.windows.count - 1 : number - 1
            if group.windows.indices.contains(index) { TabRegistry.shared.select(group.windows[index]) }
        }
    }
}
