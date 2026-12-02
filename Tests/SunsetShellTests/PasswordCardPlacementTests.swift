import SunsetShellModel
import Testing

/// Tests for the password card sidebar-depth breakpoint (t461, n165).
@Suite("Password card placement")
struct PasswordCardPlacementTests {
    @Test func `wide window with docked Passwords sidebar uses narrow second sidebar column`() {
        let sidebarWidth = 260.0
        let breakpoint = sidebarWidth + PasswordCardPlacement.columnWidth + PasswordCardPlacement.minimumPaneWidth
        #expect(
            PasswordCardPlacement.mode(
                windowWidth: breakpoint,
                sidebarDocked: true,
                sidebarTotalWidth: sidebarWidth,
                showingPasswordsSidebar: true
            ) == .sidebarColumn
        )
        #expect(
            PasswordCardPlacement.mode(
                windowWidth: breakpoint + 200,
                sidebarDocked: true,
                sidebarTotalWidth: sidebarWidth,
                showingPasswordsSidebar: true
            ) == .sidebarColumn
        )
    }

    @Test func `narrow window past tightness breakpoint falls back to full pane`() {
        let sidebarWidth = 260.0
        let breakpoint = sidebarWidth + PasswordCardPlacement.columnWidth + PasswordCardPlacement.minimumPaneWidth
        #expect(
            PasswordCardPlacement.mode(
                windowWidth: breakpoint - 1,
                sidebarDocked: true,
                sidebarTotalWidth: sidebarWidth,
                showingPasswordsSidebar: true
            ) == .fullPane
        )
        #expect(
            PasswordCardPlacement.mode(
                windowWidth: 600,
                sidebarDocked: true,
                sidebarTotalWidth: sidebarWidth,
                showingPasswordsSidebar: true
            ) == .fullPane
        )
    }

    @Test func `floating sidebar or non-Passwords sidebar opens password card as full pane`() {
        #expect(
            PasswordCardPlacement.mode(
                windowWidth: 1600,
                sidebarDocked: false,
                sidebarTotalWidth: 260,
                showingPasswordsSidebar: true
            ) == .fullPane
        )
        #expect(
            PasswordCardPlacement.mode(
                windowWidth: 1600,
                sidebarDocked: true,
                sidebarTotalWidth: 260,
                showingPasswordsSidebar: false
            ) == .fullPane
        )
    }
}
