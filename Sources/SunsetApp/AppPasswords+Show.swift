import SunsetAppCore
import SunsetConfig
import SunsetCredentials
import SunsetPane
import SunsetShell
import SunsetShellBridge
import SunsetShellModel

extension AppPasswords {
    /// The vault's page in the window: its tab (the one that is there, else a new one), on `entry`.
    static func content(in tabs: TabsModel) -> PasswordsContent? {
        tabs.single(kind: PasswordsContent.kind) as? PasswordsContent
    }

    /// Whether `tabs` currently hosts the password card as a narrow second sidebar column rather than a full pane (t461).
    static func usesSidebarColumn(in tabs: TabsModel, configuration: Configuration = AppConfiguration.shared.shown)
        -> Bool
    {
        let settings = ShellSettings(configuration)
        let showingPasswords = tabs.librarySection(settings) == .passwords
        let sidebarTotal =
            configuration.sidebar.width + LibrarySidebar.extraWidth(tabs, settings, floating: false)
        return PasswordCardPlacement.mode(
            windowWidth: tabs.windowWidth,
            sidebarDocked: configuration.sidebarDocked,
            sidebarTotalWidth: sidebarTotal,
            showingPasswordsSidebar: showingPasswords
        ) == .sidebarColumn
    }

    /// The entry currently open in either the second sidebar column or the full vault pane.
    static func selectedEntry(in tabs: TabsModel) -> VaultEntry.ID? {
        tabs.selectedPasswordID ?? content(in: tabs)?.selected
    }

    /// Opens `entry`: as a narrow second sidebar column beside the Passwords list when the window has room, or as a
    /// full pane past the tightness breakpoint (t461). `editing`: ready to be filled in (a new entry).
    static func show(_ entry: VaultEntry.ID, in tabs: TabsModel, editing: Bool = false) {
        if usesSidebarColumn(in: tabs) {
            tabs.editsSelectedPassword = editing
            tabs.selectedPasswordID = entry
            return
        }
        tabs.selectedPasswordID = nil
        tabs.editsSelectedPassword = false
        let shown = tabs.showSingle(.passwords) as? PasswordsContent
        shown?.editsOnOpen = editing
        shown?.selected = entry
    }

    /// Moves an open sidebar password card to a full pane when the window narrows past the breakpoint (t461).
    static func reconcilePlacement(in tabs: TabsModel, configuration: Configuration) {
        guard let id = tabs.selectedPasswordID else { return }
        let settings = ShellSettings(configuration)
        // Left the Passwords section: close the second depth cleanly without opening a full pane.
        guard tabs.librarySection(settings) == .passwords else {
            tabs.selectedPasswordID = nil
            tabs.editsSelectedPassword = false
            return
        }
        if !usesSidebarColumn(in: tabs, configuration: configuration) {
            let editing = tabs.editsSelectedPassword
            tabs.selectedPasswordID = nil
            tabs.editsSelectedPassword = false
            let shown = tabs.showSingle(.passwords) as? PasswordsContent
            shown?.editsOnOpen = editing
            shown?.selected = id
        }
    }
}
