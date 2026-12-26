import SunsetConfig
import Testing

@testable import SunsetAppCore

/// Regression tests verifying light/dark scheme resolution and ShownConfiguration switching
/// across manual (`.light` / `.dark`) and automatic (`.system`) modes.
@Suite("Scheme switching and ShownConfiguration")
struct SchemeResolutionTests {
    @Test func `locked light and dark schemes ignore system appearance while system follows it`() {
        #expect(ShownConfiguration.isLight(for: .light, systemIsLight: false))
        #expect(ShownConfiguration.isLight(for: .light, systemIsLight: true))
        #expect(!ShownConfiguration.isLight(for: .dark, systemIsLight: true))
        #expect(!ShownConfiguration.isLight(for: .dark, systemIsLight: false))
        #expect(ShownConfiguration.isLight(for: .system, systemIsLight: true))
        #expect(!ShownConfiguration.isLight(for: .system, systemIsLight: false))
    }

    @Test func `switching between dark and light produces distinct terminal palettes and backgrounds`() {
        let base = Configuration()
        let darkShown = ShownConfiguration.make(base, light: false)
        let lightShown = ShownConfiguration.make(base, light: true)

        #expect(darkShown.colors.background == [0x1E, 0x1E, 0x1E])
        #expect(lightShown.colors.background == Configuration.Colors.lightBackground)
        #expect(darkShown.colors.foreground != lightShown.colors.foreground)
        #expect(darkShown.colors.ansi != lightShown.colors.ansi)
    }
}
