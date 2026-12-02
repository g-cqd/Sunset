/// Whether a password entry's detail card fits as a narrow second sidebar depth beside the Passwords list, or must open
/// as a full pane instead because the window is too tight (t461, n165).
package struct PasswordCardPlacement: Sendable, Equatable {
    /// Where the password card should be displayed.
    package enum Mode: Sendable, Equatable {
        /// A narrow second sidebar column beside the Passwords list, leaving the active pane visible beside it.
        case sidebarColumn
        /// A full pane (the `PasswordsContent` tab), used when the window is too tight or the sidebar is not docked.
        case fullPane
    }

    /// The width of the password detail column when shown as a second sidebar depth (320 pt, matching `Design.Width.popover`).
    package static let columnWidth = Design.Width.popover
    /// The minimum width left for the main pane area so a second sidebar column does not crowd the active page/terminal
    /// (420 pt, matching `Design.Size.settingsPageMinimum`).
    package static let minimumPaneWidth = Design.Size.settingsPageMinimum

    /// Chooses whether a password card fits as a second sidebar depth in a window of `windowWidth` points.
    /// Requires the docked sidebar to be on the Passwords Library section and enough remaining pane width past the
    /// tightness breakpoint (`sidebarTotalWidth + columnWidth + minimumPaneWidth`).
    package static func mode(
        windowWidth: Double,
        sidebarDocked: Bool,
        sidebarTotalWidth: Double,
        showingPasswordsSidebar: Bool
    ) -> Mode {
        guard sidebarDocked, showingPasswordsSidebar else { return .fullPane }
        let remainingPaneWidth = windowWidth - sidebarTotalWidth - columnWidth
        return remainingPaneWidth >= minimumPaneWidth ? .sidebarColumn : .fullPane
    }
}
