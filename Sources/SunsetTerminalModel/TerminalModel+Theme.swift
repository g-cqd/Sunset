import SunsetCore
import SunsetHost
import SunsetRuntime

extension TerminalModel {
    /// Applies updated terminal colors and clears `lastSurface` so background tabs never flash stale scheme pixels.
    package func apply(colors: DefaultColors) {
        guard colors != defaultColors else { return }
        defaultColors = colors
        lastSurface = nil
        guard let session else { return }
        runtime.task { [weak self] in
            await colors.apply(to: session)
            self?.requestFrame()
        }
    }

    package func apply(font newFont: FontSettings) {
        guard newFont != font else { return }
        font = newFont
        makeRenderer()
        viewResized(pixelWidth: viewPixels.width, pixelHeight: viewPixels.height, scale: scale)
    }

    package func apply(topInset points: Double) {
        guard points != topInsetPoints else { return }
        topInsetPoints = points
        makeRenderer()
        viewResized(pixelWidth: viewPixels.width, pixelHeight: viewPixels.height, scale: scale)
    }

    package func apply(padding points: Double) {
        guard points != paddingPoints else { return }
        paddingPoints = points
        makeRenderer()
        viewResized(pixelWidth: viewPixels.width, pixelHeight: viewPixels.height, scale: scale)
    }

    package func apply(backgroundAlpha alpha: UInt8) {
        guard alpha != backgroundAlpha else { return }
        backgroundAlpha = alpha
        requestFrame()
    }

    /// The window's settings it has now.
    package var settings: TerminalSettings {
        TerminalSettings(
            colors: defaultColors,
            padding: paddingPoints,
            backgroundAlpha: backgroundAlpha,
            scroll: scroll,
            renderer: rendererChoice,
            blink: blinkSchedule
        )
    }

    /// Takes a window's settings, and sets itself up again only when they differ from its own: a window gives them to its
    /// terminals each time one comes back on screen (t459: a kept entry shown again kept the colours from before a switch
    /// to light). Invalidates `lastSurface` whenever colors or opacity change so a hidden tab never flashes stale
    /// colors when switched back to.
    /// - Returns: whether it took them.
    @discardableResult
    package func apply(_ new: TerminalSettings) -> Bool {
        guard new != settings else { return false }
        let colorsChanged = new.colors != defaultColors || new.backgroundAlpha != backgroundAlpha
        defaultColors = new.colors
        paddingPoints = new.padding
        backgroundAlpha = new.backgroundAlpha
        scroll = new.scroll
        rendererChoice = new.renderer
        blinkSchedule = new.blink
        if colorsChanged { lastSurface = nil }
        applyLayout()
        return true
    }

    /// The model's settings (colours, padding, alpha, inset) were set directly: bring the renderer, the grid and the colours in line with them.
    package func applyLayout() {
        if renderer != nil {
            makeRenderer()
            viewResized(pixelWidth: viewPixels.width, pixelHeight: viewPixels.height, scale: scale)
        }
        if let session {
            let colors = defaultColors
            runtime.task { [weak self] in
                await colors.apply(to: session)
                self?.requestFrame()
            }
        }
        requestFrame()
    }
}
