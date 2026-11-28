package import SunsetConfig

/// The configuration the windows are drawn with (`AppConfiguration` made it in the app target): each look setting's value
/// in the scheme the app is drawn in (design 0009), and, unless `appearance.followsAccessibility` is off, macOS's
/// accessibility display settings (the HIG: honour them): Reduce Transparency makes the window's background the window's
/// own colour and the terminal opaque; Increase Contrast makes the terminal's text black or white.
package enum ShownConfiguration {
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
