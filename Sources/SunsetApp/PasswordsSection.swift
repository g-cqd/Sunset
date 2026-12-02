import SunsetAppCore
import SunsetCredentials
import SunsetMetrics
import SunsetPane
import SunsetShell
import SwiftUI

/// The Library's Passwords section (roadmap 0091 E, ADR-0116): set up the vault, unlock it, or its entries. While it is
/// unlocked and shown, the window is left out of screen capture and sharing.
struct PasswordsSection: View {
    let layout: LayoutMetrics
    let query: String
    /// The window: where an entry chosen opens.
    let tabs: TabsModel?
    private let model = AppPasswords.model

    var body: some View {
        Group {
            switch model.state {
                case .none: invitation
                case .locked: unlock
                case .unlocked: list
            }
        }
        .background(CaptureExclusion(excluded: model.state == .unlocked))
    }

    private var invitation: some View {
        VStack(alignment: .leading, spacing: Design.Space.s) {
            Text("Keep passwords, cards and notes in a vault of your own, sealed on this Mac.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Set Up Passwords\u{2026}") { PasswordsSetupWindow.present(model: model) }
        }
        .padding(.leading, layout.tabPaddingLeading)
        .padding(.top, Design.Space.m)
    }

    /// Locked: said, and unlocked on the vault's page, where there is room for it.
    private var unlock: some View {
        VStack(alignment: .leading, spacing: Design.Space.s) {
            Text("Your passwords are locked.").foregroundStyle(.secondary)
            Button("Unlock\u{2026}") { tabs?.showSingle(.passwords) }
        }
        .padding(.leading, layout.tabPaddingLeading)
        .padding(.top, Design.Space.m)
    }

    @ViewBuilder private var list: some View {
        if let code = model.unkeptCode {
            UnkeptRecoveryCode(code: code, done: "I Kept It", leading: layout.tabPaddingLeading) { model.codeKept() }
                .padding(.vertical, Design.Space.m)
        }
        let found = EntrySearch.matching(query, in: model.entries)
        if found.isEmpty {
            Text(model.entries.isEmpty ? "No entries yet: + makes one" : "No entry matches")
                .foregroundStyle(.secondary)
                .padding(.leading, layout.tabPaddingLeading)
                .padding(.top, Design.Space.m)
        }
        ForEach(found) { entry in
            PasswordEntryRow(
                entry: entry,
                isSelected: tabs.flatMap(AppPasswords.selectedEntry(in:)) == entry.id,
                layout: layout,
                open: { if let tabs { AppPasswords.show(entry.id, in: tabs) } },
                remove: {
                    if tabs?.selectedPasswordID == entry.id { tabs?.selectedPasswordID = nil }
                    try? model.remove(entry.id)
                }
            )
        }
    }
}
