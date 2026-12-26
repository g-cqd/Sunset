import AppKit
import SunsetRuntime
import SunsetWeb

/// Pages and documents that follow the system's scheme (`appearance.contentFollows` off) change with it, whatever
/// Sunset's own scheme is.
@MainActor enum AppPageScheme {
    private static var observer: (any NSObjectProtocol)?

    /// Starts watching the system's light and dark, once.
    static func watchSystem() {
        guard observer == nil else { return }
        observer = DistributedNotificationCenter.default()
            .addObserver(
                forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
                object: nil,
                queue: .main
            ) { _ in
                MainActor.assumeIsolated {
                    for page in TabRegistry.shared.allWindows().flatMap(\.tabs.allPages) { page.applyPageScheme() }
                    AppConfiguration.shared.applyScheme()
                    // Re-check one turn later in case AppKit finishes updating `NSApp.effectiveAppearance` after the
                    // distributed notification fires.
                    AppConfiguration.shared.runtime.task { @MainActor in
                        await AppConfiguration.shared.runtime.sleep(for: .milliseconds(50))
                        AppConfiguration.shared.refreshShown()
                    }
                }
            }
    }
}
