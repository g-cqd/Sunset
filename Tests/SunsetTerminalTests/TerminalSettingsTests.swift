import CoreGraphics
import SunsetConfig
import SunsetCore
import SunsetRender
import Testing

@testable import SunsetTerminalModel

/// t459 ("some terminals keep a dark tint and some don't"): a terminal of a kept entry not on screen missed a switch to
/// light, and kept the dark background. A window gives its settings again each time an entry comes back on screen; a
/// terminal takes them only when they differ from its own, so giving them is cheap.
@MainActor @Suite("A terminal takes a window's settings")
struct TerminalSettingsTests {
    private func settings(background: RGB) -> TerminalSettings {
        var colors = DefaultColors()
        colors.background = background
        return TerminalSettings(
            colors: colors,
            padding: 6,
            backgroundAlpha: 230,
            scroll: Configuration.Scroll(),
            renderer: .auto,
            blink: BlinkSchedule()
        )
    }

    @Test func `settings that differ are taken, its background follows; the same again change nothing`() {
        let terminal = TerminalModel()
        let dark = settings(background: RGB(20, 20, 20))
        #expect(terminal.apply(dark))
        #expect(terminal.settings == dark && terminal.paddingPoints == 6 && terminal.backgroundAlpha == 230)
        #expect(!terminal.apply(dark), "given again: nothing to do")
        let light = settings(background: RGB(250, 250, 250))
        #expect(terminal.apply(light))
        #expect(terminal.layerBackground.components?.first.map { $0 > 0.9 } == true, "the light background")
    }
}
