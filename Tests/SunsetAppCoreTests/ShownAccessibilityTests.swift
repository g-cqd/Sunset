import SunsetConfig
import Testing

@testable import SunsetAppCore

/// macOS's accessibility display settings change the look (the HIG): Reduce Transparency makes the window opaque, Increase
/// Contrast the terminal's text black or white; `appearance.followsAccessibility` off, neither does.
@Suite("Reduce Transparency and Increase Contrast")
struct ShownAccessibilityTests {
    private var see: Configuration {
        var configuration = Configuration()
        configuration.window.material = .glass
        configuration.appearance.tintColor = [10, 20, 30]
        configuration.terminal.opacity = 0.6
        return configuration
    }

    @Test func `reduced transparency: the window's own colour, the terminal opaque; in both schemes`() {
        for light in [false, true] {
            let shown = ShownConfiguration.make(see, light: light, accessibility: .init(reduceTransparency: true))
            #expect(shown.window.material == .color && shown.appearance.tintColor == nil)
            #expect(shown.terminal.opacity == 1 && shown.windowOpaque)
        }
        #expect(ShownConfiguration.make(see, light: false).window.material == .glass, "untouched without it")
    }

    @Test func `increased contrast: black text in light, white in dark; nothing when not followed`() {
        let contrast = ShownConfiguration.Accessibility(increaseContrast: true)
        #expect(ShownConfiguration.make(see, light: true, accessibility: contrast).colors.foreground == [0, 0, 0])
        #expect(
            ShownConfiguration.make(see, light: false, accessibility: contrast).colors.foreground == [255, 255, 255]
        )
        var opted = see
        opted.appearance.followsAccessibility = false
        let both = ShownConfiguration.Accessibility(reduceTransparency: true, increaseContrast: true)
        #expect(ShownConfiguration.make(opted, light: false, accessibility: both) == opted)
    }
}
