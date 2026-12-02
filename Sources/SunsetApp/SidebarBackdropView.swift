import AemiFX
import AppKit
import CoreFoundation
import SunsetConfig
import SunsetShell

/// The AppKit view of `SidebarBackdrop`. When `look.withinWindow` is true (floating sidebar and Now Playing cards),
/// `NSVisualEffectView` uses `.withinWindow` blending and a pre-commit RunLoop observer clears `CABackdropLayer.windowServerAware`
/// on both `NSVisualEffectView` and `NSGlassEffectView` so glass and material sample the web page / terminal inside the window
/// instead of the desktop behind a non-opaque `SkyWindow`.
final class SidebarBackdropView: NSView {
    var look: SidebarLook? {
        didSet {
            if look != oldValue { rebuild() }
        }
    }
    private var content: NSView?
    private var tintOverlay: NSView?
    private var observer: CFRunLoopObserver?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    isolated deinit {
        if let observer {
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateObserver()
        applyWithinWindowIfNeeded()
    }

    override func layout() {
        super.layout()
        content?.frame = bounds
        tintOverlay?.frame = bounds
        applyWithinWindowIfNeeded()
    }

    private func updateObserver() {
        if let observer {
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
            self.observer = nil
        }
        guard window != nil, look?.withinWindow == true else { return }
        // Core Animation commits at order 2_000_000 in beforeWaiting | exit; running at 1_999_900 executes after
        // AppKit and SwiftUI (`SDFLayer`) finish layout/display and right before CA commits the layer tree.
        let activities = CFRunLoopActivity.beforeWaiting.rawValue | CFRunLoopActivity.exit.rawValue
        let created = CFRunLoopObserverCreateWithHandler(nil, activities, true, 1_999_900) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.applyWithinWindowIfNeeded() }
        }
        if let created {
            CFRunLoopAddObserver(CFRunLoopGetMain(), created, .commonModes)
            observer = created
        }
    }

    private func applyWithinWindowIfNeeded() {
        guard look?.withinWindow == true, let layer else { return }
        BackdropLayers.keepWithinWindow(in: layer)
    }

    private func rebuild() {
        content?.removeFromSuperview()
        content = nil
        tintOverlay?.removeFromSuperview()
        tintOverlay = nil
        updateObserver()
        guard let look else { return }
        let view = makeMaterialView(for: look)
        view.frame = bounds
        view.autoresizingMask = [.width, .height]
        addSubview(view)
        // A blur of its own over any background but an opaque colour.
        if !(look.material == .color && (look.tint == nil || look.tintAlpha >= 1)),
            look.blur > 0,
            let blur = WindowBackdrop.makeBlurHostView(in: bounds, radius: look.blur, withinWindow: look.withinWindow)
        {
            view.addSubview(blur)
        }
        // On dark glass, `NSGlassEffectView.tintColor` applies the tint natively (matching `WindowBackdrop`); on light
        // glass (or material/colour), lay the tint over as a view.
        let needsOverlay = look.material != .glass || look.light
        if needsOverlay, let tintColor = tintNSColor(for: look) {
            let overlay = NSView(frame: bounds)
            overlay.autoresizingMask = [.width, .height]
            overlay.wantsLayer = true
            overlay.layer?.backgroundColor = tintColor.cgColor
            addSubview(overlay)
            tintOverlay = overlay
        }
        content = view
        applyWithinWindowIfNeeded()
    }

    private func tintNSColor(for look: SidebarLook) -> NSColor? {
        WindowLook.tintNSColor(rgb: look.tint, alpha: look.tintAlpha)
    }

    private func makeMaterialView(for look: SidebarLook) -> NSView {
        switch look.material {
            // A colour: the tint (laid over by `rebuild`), or with none the window's own colour, raised for sidebar cards
            // and exact for window-matched surfaces.
            case .color:
                let view = NSView()
                guard look.tint == nil else { return view }
                view.wantsLayer = true
                var fill = NSColor.windowBackgroundColor.cgColor
                effectiveAppearance.performAsCurrentDrawingAppearance {
                    if look.sidebarMaterial {
                        fill =
                            (NSColor.windowBackgroundColor.blended(withFraction: Design.Raised.lighten, of: .white)
                            ?? .windowBackgroundColor)
                            .cgColor
                    } else {
                        fill = NSColor.windowBackgroundColor.cgColor
                    }
                }
                view.layer?.backgroundColor = fill
                return view
            case .material:
                return Self.effect(
                    look.thickness.systemMaterial(sidebar: look.sidebarMaterial),
                    withinWindow: look.withinWindow
                )
            case .glass:
                let glass = NSGlassEffectView()
                glass.style = look.glass == .clear ? .clear : .regular
                glass.cornerRadius = 0
                glass.tintColor = tintNSColor(for: look)
                return glass
        }
    }

    private static func effect(_ material: NSVisualEffectView.Material, withinWindow: Bool) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = withinWindow ? .withinWindow : .behindWindow
        view.state = .active
        return view
    }
}
