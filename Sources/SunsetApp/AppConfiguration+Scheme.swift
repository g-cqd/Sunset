import AppKit
import SunsetAppCore
import SunsetConfig
import SunsetCore
import SunsetDocuments
import SunsetHost
import SunsetPane
import SunsetRender
import SunsetRuntime
import SunsetShell
import SunsetStorage
import SunsetTerminal
import SunsetWeb

/// The scheme the app is drawn in, and what follows from it: each look setting's value in that scheme, macOS's
/// accessibility display settings, and the scheme documents are drawn in (design 0009).
extension AppConfiguration {
    /// `appearance.scheme` for the whole app (Settings, panels, menus), not only the terminal windows: dark or light locks it,
    /// system follows the Mac. Also synchronizes every open window's `appearance` immediately so manual and automatic
    /// scheme switches take effect without waiting for SwiftUI layout passes.
    func applyScheme() {
        let targetAppearance = configuration.appearance.scheme.nsAppearance
        NSApp?.appearance = targetAppearance
        if let app = NSApp {
            for window in app.windows where window.appearance?.name != targetAppearance?.name {
                window.appearance = targetAppearance
            }
        }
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

    /// Resolves whether macOS is currently in Light Mode, consulting `UserDefaults` (`AppleInterfaceStyle`) directly
    /// when `NSApp.effectiveAppearance` lags behind a `DistributedNotificationCenter` theme flip or a manual switch
    /// back to `.system`.
    private static var systemIsLightNow: Bool {
        !WebContent.systemIsDark
    }

    func refreshShown() {
        let light = ShownConfiguration.isLight(
            for: configuration.appearance.scheme,
            systemIsLight: Self.systemIsLightNow
        )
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
        if isInitialized { applyColorsToAllOpenTerminals(from: next) }
    }

    /// Pushes updated terminal colors and settings to EVERY open terminal across all Spaces, pinned tabs, and favorites
    /// (not only the currently visible tab), so switching tabs never reveals a terminal still holding stale scheme colors.
    private func applyColorsToAllOpenTerminals(from shown: Configuration) {
        let colors = DefaultColors(
            shown.colors,
            cursorShape: shown.cursorShape,
            blinks: shown.cursorBlinks
        )
        let blink = BlinkSchedule(stopAfter: shown.cursorBlinkTimeout.map { Duration.seconds($0) })
        let settings = TerminalSettings(
            colors: colors,
            padding: shown.terminalPadding,
            backgroundAlpha: shown.backgroundAlpha,
            scroll: shown.scroll,
            renderer: shown.renderer,
            blink: blink
        )
        var visited = Set<ObjectIdentifier>()
        func visit(_ content: any PaneContent) {
            guard let terminal = content as? TerminalModel else { return }
            let id = ObjectIdentifier(terminal)
            guard visited.insert(id).inserted else { return }
            terminal.apply(settings)
        }
        for space in AppSpaces.all.spaces {
            for content in space.contents.values { visit(content) }
            for content in space.favorites.contents.values { visit(content) }
        }
        for content in AppFavorites.pinned.contents.values { visit(content) }
        for entry in TabRegistry.shared.allWindows() {
            for content in entry.tabs.everyContent { visit(content) }
            for content in entry.tabs.peeks.values { visit(content) }
        }
    }
}
