import SunsetPane
import SunsetShell
import SunsetShellBridge
import SwiftUI

/// The Pinned grid from the menu bar (P-b).
extension AppActions {
    /// Pins the tab or the favourite the acting window shows, or unpins the pinned entry it shows (it is a tab again).
    func togglePinned() {
        toggleKept(pin: true)
    }

    /// Keeps the tab the acting window shows in the Favorites; takes the favourite it shows out, as a tab; makes the
    /// pinned entry it shows a favourite.
    func toggleFavorite() {
        toggleKept(pin: false)
    }

    private func toggleKept(pin: Bool) {
        guard let tabs = TabRegistry.shared.tabs(for: TabRegistry.shared.actingWindow) else { return }
        withAnimation(ShellSettings(AppConfiguration.shared.configuration).layout.smooth) {
            if let entry = tabs.workspace.selectedEntry {
                let pinned = tabs.isPinned(entry)
                if pin {
                    if pinned { tabs.release(entry: entry) } else { tabs.pin(entry: entry) }
                } else {
                    if pinned { tabs.favorite(pinned: entry) } else { tabs.release(entry: entry) }
                }
            } else if let item = tabs.workspace.selectedID {
                if pin { tabs.pin(item: item) } else { tabs.keep(item: item) }
            }
        }
    }
}
