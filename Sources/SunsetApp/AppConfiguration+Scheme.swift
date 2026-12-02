import AppKit
import SunsetAppCore
import SunsetConfig
import SunsetDocuments
import SunsetRuntime
import SunsetStorage
import SunsetWeb

/// The scheme the app is drawn in, and what follows from it: each look setting's value in that scheme, macOS's
/// accessibility display settings, and the scheme documents are drawn in (design 0009).
extension AppConfiguration {
    /// `appearance.scheme` for the whole app (Settings, panels, menus), not only the terminal windows: dark or light locks it,
    /// system follows the Mac.
    func applyScheme() {
        NSApp?.appearance = configuration.appearance.scheme.nsAppearance
        AppPageScheme.watchSystem()
        if accessibilityWatch == nil {
            // Reduce Transparency and Increase Contrast turned on or off in System Settings.
            accessibilityWatch = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
                object: nil,
                queue: .main
            ) { _ in
                MainActor.assumeIsolated { AppConfiguration.shared.refreshShown() }
            }
        }
        if appearanceWatch == nil, let app = NSApp {
            appearanceWatch = app.observe(\.effectiveAppearance) { [runtime] _, _ in
                runtime.task { @MainActor in
                    AppConfiguration.shared.refreshShown()
                }
            }
        }
        refreshShown()
    }

    func refreshShown() {
        let light: Bool =
            switch configuration.appearance.scheme {
                case .light: true
                case .dark: false
                case .system: NSApp?.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .aqua
            }
        let display = NSWorkspace.shared
        let next = ShownConfiguration.make(
            configuration,
            light: light,
            accessibility: .init(
                reduceTransparency: display.accessibilityDisplayShouldReduceTransparency,
                increaseContrast: display.accessibilityDisplayShouldIncreaseContrast
            )
        )
        if light != isLight { isLight = light }
        // Documents in the system's scheme when the app's is forced and content does not follow it.
        let appearance = configuration.appearance
        let ownScheme = appearance.scheme != .system && !appearance.contentFollows
        let drawnDark = ownScheme ? WebContent.systemIsDark : nil
        let look = SunsetStore.shared.openDocuments.look
        if look.drawnDark != drawnDark { look.drawnDark = drawnDark }
        if next != shown {
            shown = next
            AppDocuments.apply(next.documents)
        }
    }
}
