package import SunsetConfig
package import SunsetRender

/// What a window sets on each of its terminals: the theme's colours and cursor, the padding, the background's opacity,
/// scrolling, the renderer and the cursor's blinking.
package struct TerminalSettings: Equatable {
    package var colors: DefaultColors
    package var padding: Double
    package var backgroundAlpha: UInt8
    package var scroll: Configuration.Scroll
    package var renderer: Configuration.Renderer
    package var blink: BlinkSchedule

    package init(
        colors: DefaultColors,
        padding: Double,
        backgroundAlpha: UInt8,
        scroll: Configuration.Scroll,
        renderer: Configuration.Renderer,
        blink: BlinkSchedule
    ) {
        self.colors = colors
        self.padding = padding
        self.backgroundAlpha = backgroundAlpha
        self.scroll = scroll
        self.renderer = renderer
        self.blink = blink
    }
}
