import AppKit
import SunsetConfig
import SunsetPane

/// What is behind a window's terminal, as the configuration says: a colour, a material or glass, a blur radius, and the tint.
struct WindowLook: Equatable {
    var material = Configuration.Material.material
    var thickness = Configuration.MaterialThickness.regular
    var glass = Configuration.Appearance.Glass.regular
    var tint: [UInt8]?
    var tintAlpha = 0.25
    var blur = 0.0
    var scheme = Configuration.Appearance.Scheme.dark
    /// The app is drawn light now: the tint is laid over regular glass as a view (measured 2026-11-13: regular glass ignores its
    /// `tintColor`, and turns dark over a dark desktop whatever the window's appearance, under the scheme's black text).
    var light = false

    init() {}

    init(_ configuration: Configuration, light: Bool = false) {
        self.light = light
        material = configuration.window.material
        thickness = configuration.window.materialThickness
        glass = configuration.appearance.glass
        tint = configuration.appearance.tintColor
        tintAlpha = configuration.appearance.tintAlpha
        blur = configuration.window.blur
        scheme = configuration.appearance.scheme
    }

    /// The tint as a colour (sRGB, with its alpha), or nil for none.
    var tintColor: NSColor? {
        Self.tintNSColor(rgb: tint, alpha: tintAlpha)
    }

    static func tintNSColor(rgb: [UInt8]?, alpha: Double) -> NSColor? {
        guard let rgb, rgb.count == 3, alpha > 0 else { return nil }
        return NSColor(
            srgbRed: Double(rgb[0]) / 255,
            green: Double(rgb[1]) / 255,
            blue: Double(rgb[2]) / 255,
            alpha: alpha
        )
    }

    /// The same look with a Space's colour in its tint: a third of it mixed into the window's own tint, so that the window
    /// is tinted and not painted (text must still read on it). A window with no tint of its own takes the colour as its
    /// tint, as faint as a tint is by default.
    /// A Space's colour in place of the tint (design 0009), at the tint's strength (a quarter with none).
    func tinted(by color: IconColor?) -> WindowLook {
        guard let color else { return self }
        var look = self
        look.tint = [color.red, color.green, color.blue]
        if tint == nil || tintAlpha <= 0 { look.tintAlpha = Self.spaceStrength }
        return look
    }

    /// A Space's colour's strength when the window has no tint of its own.
    static let spaceStrength = 0.25

    /// Nothing shows through: a colour with no tint (the window's own) or a tint at full strength.
    var isOpaque: Bool {
        material == .color && (tint == nil || tintAlpha >= 1)
    }

    /// The colour of an opaque window: the tint, or the window's own.
    var opaqueColor: NSColor {
        tintColor ?? .windowBackgroundColor
    }
}
