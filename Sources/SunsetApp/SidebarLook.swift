import SunsetConfig
import SunsetPane

/// What is behind a floating sidebar panel, preview card, or Now Playing card: the window's settings (material,
/// thickness, glass style, tint — including the active Space's tint when given — and blur), plus `withinWindow` so
/// surfaces floating over a web page or terminal blend against that in-window content rather than what lies behind
/// the window.
struct SidebarLook: Equatable {
    var material: Configuration.Material
    var thickness: Configuration.MaterialThickness
    var glass: Configuration.Appearance.Glass
    var tint: [UInt8]?
    var tintAlpha: Double
    var blur: Double
    var withinWindow: Bool
    /// When `false`, uses the window's own material (`systemMaterial(sidebar: false)`) rather than `.sidebar`.
    var sidebarMaterial: Bool
    /// When `true` on regular glass, lays the tint over the glass view (regular glass ignores `tintColor` in light mode).
    var light: Bool

    init(
        _ configuration: Configuration,
        withinWindow: Bool = true,
        sidebarMaterial: Bool = true,
        light: Bool = false
    ) {
        material = configuration.window.material
        thickness = configuration.window.materialThickness
        glass = configuration.appearance.glass
        tint = configuration.appearance.tintColor
        tintAlpha = configuration.appearance.tintAlpha
        blur = configuration.window.blur
        self.withinWindow = withinWindow
        self.sidebarMaterial = sidebarMaterial
        self.light = light
    }

    /// Exact match of a window's look (material, thickness, glass style, Space-aware tint, and blur), sampled against
    /// what is inside the window when floating over the panes (t458).
    init(_ windowLook: WindowLook, withinWindow: Bool = true, sidebarMaterial: Bool = false) {
        material = windowLook.material
        thickness = windowLook.thickness
        glass = windowLook.glass
        tint = windowLook.tint
        tintAlpha = windowLook.tintAlpha
        blur = windowLook.blur
        self.withinWindow = withinWindow
        self.sidebarMaterial = sidebarMaterial
        light = windowLook.light
    }
}
