import AppKit
import SunsetConfig
import SunsetPane
import Testing

@testable import SunsetApp

@MainActor
struct PreviewBackdropTests {
    @Test func `SidebarLook from WindowLook carries exact material, thickness, glass, Space tint, and blur`() {
        var config = Configuration()
        config.window.material = .material
        config.window.materialThickness = .ultraThin
        config.window.blur = 24
        config.appearance.glass = .clear
        config.appearance.tintColor = [20, 40, 80]
        config.appearance.tintAlpha = 0.35

        let windowLook = WindowLook(config, light: true).tinted(by: IconColor(red: 180, green: 60, blue: 40))
        let previewLook = SidebarLook(windowLook)

        #expect(previewLook.material == .material)
        #expect(previewLook.thickness == .ultraThin)
        #expect(previewLook.glass == .clear)
        #expect(previewLook.blur == 24)
        #expect(previewLook.tint == [180, 60, 40])
        #expect(previewLook.tintAlpha == 0.35)
        #expect(previewLook.light == true)
        #expect(previewLook.withinWindow == true)
        #expect(previewLook.sidebarMaterial == false)
    }

    @Test func `SidebarBackdropView applies window material, blur, and tint overlay cleanly across updates`() {
        let view = SidebarBackdropView(frame: NSRect(x: 0, y: 0, width: 280, height: 180))

        var config = Configuration()
        config.window.material = .material
        config.window.materialThickness = .regular
        config.window.blur = 18
        config.appearance.tintColor = [10, 20, 30]
        config.appearance.tintAlpha = 0.25

        let look1 = SidebarLook(WindowLook(config, light: false))
        view.look = look1
        #expect(view.subviews.count == 2)
        let effect = view.subviews.first as? NSVisualEffectView
        #expect(effect?.material == .underWindowBackground)
        #expect(effect?.blendingMode == .withinWindow)
        #expect(effect?.subviews.count == 1, "blur host view installed inside material view")

        // Updating to a new look must remove the previous tint overlay rather than stacking overlays.
        config.window.material = .glass
        config.appearance.glass = .clear
        config.window.blur = 0
        view.look = SidebarLook(WindowLook(config, light: false))
        #expect(view.subviews.count == 1, "dark glass uses native tintColor with no stacked tint overlay")
        let glass = view.subviews.first as? NSGlassEffectView
        #expect(glass?.style == .clear)
        #expect(glass?.tintColor != nil)

        // In light mode, glass also adds the tint overlay (matching WindowBackdrop).
        view.look = SidebarLook(WindowLook(config, light: true))
        #expect(view.subviews.count == 2, "light glass adds tint overlay view on top")
    }
}
