// @dl:disable near-clone -- @Proof/@Spec formal contract attribute block shares macro syntax across verified kernels
internal import Contracts
package import SunsetConfig

/// The configuration the windows are drawn with (`AppConfiguration` made it in the app target): each look setting's value
/// in the scheme the app is drawn in (design 0009), and, unless `appearance.followsAccessibility` is off, macOS's
/// accessibility display settings (the HIG: honour them): Reduce Transparency makes the window's background the window's
/// own colour and the terminal opaque; Increase Contrast makes the terminal's text black or white.
package enum ShownConfiguration {
    /// Resolves whether the app should draw in light mode from the configured scheme (`0 = dark`, `1 = light`, `2 = system`)
    /// and the system's current appearance (`systemIsLight`: `0 = dark`, `1 = light`).
    /// Locked light/dark schemes always win over the system appearance; `.system` strictly tracks `systemIsLight`.
    @Proof(.realizes, .smt2("resolvedSchemeIsLight"))
    @Spec(
        requires: [
            "schemeTag >= 0", "schemeTag <= 2",
            "systemIsLight >= 0", "systemIsLight <= 1"
        ],
        ensures: [
            "implies(schemeTag == 0, !result)",
            "implies(schemeTag == 1, result)",
            "implies(schemeTag == 2 && systemIsLight == 1, result)",
            "implies(schemeTag == 2 && systemIsLight == 0, !result)"
        ]
    )
    package static func resolvedSchemeIsLight(schemeTag: Int, systemIsLight: Int) -> Bool {
        if schemeTag == 0 { return false }
        if schemeTag == 1 { return true }
        return systemIsLight == 1
    }

    package static func isLight(for scheme: Configuration.Appearance.Scheme, systemIsLight: Bool) -> Bool {
        let tag: Int =
            switch scheme {
                case .dark: 0
                case .light: 1
                case .system: 2
            }
        return resolvedSchemeIsLight(schemeTag: tag, systemIsLight: systemIsLight ? 1 : 0)
    }

    /// macOS's display settings that change the look.
    package struct Accessibility: Equatable, Sendable {
        package var reduceTransparency = false
        package var increaseContrast = false

        package init(reduceTransparency: Bool = false, increaseContrast: Bool = false) {
            self.reduceTransparency = reduceTransparency
            self.increaseContrast = increaseContrast
        }
    }

    package static func make(_ configuration: Configuration, light: Bool, accessibility: Accessibility = .init())
        -> Configuration
    {
        var shown = configuration.inScheme(light: light)
        guard configuration.appearance.followsAccessibility else { return shown }
        if accessibility.reduceTransparency {
            shown.window.material = .color
            shown.appearance.tintColor = nil
            shown.terminal.opacity = 1
        }
        if accessibility.increaseContrast {
            shown.colors.foreground = light ? [0, 0, 0] : [0xFF, 0xFF, 0xFF]
        }
        return shown
    }
}
