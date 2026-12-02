import SunsetAppCore
import SunsetConfig
import SunsetCredentials
import SunsetPane
import SunsetShell
import SwiftUI

/// The narrow second sidebar depth showing a selected password card beside the Library's Passwords list (t461, n165).
/// Leaves the active pane visible beside it when the window is wide enough; falls back to the full `PasswordsPage`
/// pane when the window crosses the tightness breakpoint.
struct PasswordSidebarColumn: View {
    let tabs: TabsModel
    let configuration: Configuration
    let entry: VaultEntry
    private let model = AppPasswords.model

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            PasswordEntryPage(entry: entry, model: model, editing: tabs.editsSelectedPassword, compact: true)
                .id(entry.id)
                .onAppear { tabs.editsSelectedPassword = false }
        }
        .frame(width: PasswordCardPlacement.columnWidth)
        .frame(maxHeight: .infinity)
        .background(CaptureExclusion(excluded: model.state == .unlocked))
    }

    private var header: some View {
        let closeHelp = "Close password card"
        let expandHelp = "Open in full pane"
        return HStack(spacing: Design.Space.xs) {
            Spacer(minLength: 0)
            RowGlyphButton(help: expandHelp, action: openInPane) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
            }
            .accessibilityLabel(expandHelp)
            RowGlyphButton(help: closeHelp, action: close) {
                Image(systemName: "xmark")
            }
            .accessibilityLabel(closeHelp)
        }
        .padding(.horizontal, Design.Space.m)
        .padding(.vertical, Design.Space.xs)
    }

    private func close() {
        tabs.selectedPasswordID = nil
        tabs.editsSelectedPassword = false
    }

    private func openInPane() {
        let id = entry.id
        tabs.selectedPasswordID = nil
        tabs.editsSelectedPassword = false
        let shown = tabs.showSingle(.passwords) as? PasswordsContent
        shown?.selected = id
    }
}
