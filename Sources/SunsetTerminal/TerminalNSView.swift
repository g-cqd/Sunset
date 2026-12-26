package import AppKit
import IOSurface
package import SunsetCore
import SunsetRender
import SunsetRenderMac

/// The AppKit side of a terminal: a layer-backed view that shows the frames the model hands it, takes the keyboard, and tells the model its size in device
/// pixels. SwiftUI hosts it (`TerminalRepresentable`); AppKit is used here because a terminal needs the raw key events, the text input system and a display
/// link, none of which SwiftUI offers.
package final class TerminalNSView: NSView {
    package let model: TerminalModel
    package var optionAsMeta = false
    private var displayLink: CADisplayLink?
    package var markedText = NSAttributedString()
    package var markedSelectedRange = NSRange(location: 0, length: 0)
    package var trackingArea: NSTrackingArea?
    /// The click that is activating the window (its event number, from `acceptsFirstMouse`), and whether its drag and release are being let go by.
    package var activatingClick: Int?
    package var ignoringActivatingClick = false
    /// The pointer shape last applied (`refreshPointer`).
    package var shownPointer: PointerShape?
    package var scroll = ScrollAccumulator()
    package var momentum = ScrollMomentum(timeConstant: 0)
    package var momentumLink: CADisplayLink?
    package var momentumEvent: NSEvent?
    private var windowObservers: [any NSObjectProtocol] = []

    package init(model: TerminalModel) {
        self.model = model
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        // The view is flipped (row 0 at the top), and in a flipped layer-backed view the layer's gravity is flipped with it: `.topLeft` put the picture at
        // the *bottom*, so it sat lower than the grid the pointer is mapped on by the pixels left over after the last whole row (up to a cell: a click
        // selected the row below). Measured: first lit row at 34 pt with `.topLeft`, 24 pt with `.bottomLeft`, where the grid starts at 20 pt.
        layer?.contentsGravity = .bottomLeft
        layer?.isOpaque = true
        model.presentFrame = { [weak self] surface in self?.show(surface) }
        model.setDisplayLinkPaused = { [weak self] paused in self?.displayLink?.isPaused = paused }
        model.safety.askBeforePasting = { [weak self] risks, text, paste in
            PasteWarning.ask(risks, text, in: self?.window, paste: paste)
        }
        // Secure input is this view's to hold for its model: it starts released, and is held again if it should be.
        let holder = ObjectIdentifier(model)
        model.safety.holdSecureInput = { SecureInput.set($0, for: holder) }
        SecureInput.set(false, for: holder)
        model.safety.secureInputHeld = false
        model.updateSecureInput()
        // A tab selected again gets a new view (SwiftUI makes one for the selected terminal): show the last frame at once instead of nothing until the
        // program next changes the screen or the cursor blinks (measured: 565 ms of blank).
        if let latest = model.lastSurface { show(latest) }
    }

    package required init?(coder: NSCoder) {
        nil
    }

    package override var acceptsFirstResponder: Bool {
        true
    }
    /// The terminal handles pointer presses itself (selection, mouse reporting), except in the top drag strip (`TerminalNSView+Mouse`).
    package override var mouseDownCanMoveWindow: Bool {
        false
    }

    /// A click (or the window) gave this terminal the keyboard: the tabs make it the focused pane of its split.
    package override func becomeFirstResponder() -> Bool {
        model.onFocusRequest()
        return super.becomeFirstResponder()
    }
    package override var isFlipped: Bool {
        true
    }

    // MARK: Display

    package override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stopGliding()
        displayLink?.invalidate()
        windowObservers.forEach { NotificationCenter.default.removeObserver($0) }
        windowObservers = []
        guard let window else { return }
        if model.gates.paneFocused { window.makeFirstResponder(self) }
        let names: [Notification.Name] = [
            NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification,
            NSWindow.didChangeOcclusionStateNotification,
            NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification
        ]
        for name in names {
            windowObservers.append(
                NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.reportWindowState() }
                }
            )
        }
        reportWindowState()
        let link = displayLink(target: self, selector: #selector(displayLinkFired))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        displayLink = link
        reportSize()
    }

    package override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        layer?.contentsScale = window?.backingScaleFactor ?? 2
        reportSize()
    }

    package override func layout() {
        super.layout()
        reportSize()
    }

    private func reportWindowState() {
        guard let window else { return }
        let visible = window.occlusionState.contains(.visible) && !window.isMiniaturized
        model.windowStateChanged(focused: window.isKeyWindow, visible: visible)
    }

    @objc private func displayLinkFired() {
        model.tick()
    }

    private func reportSize() {
        let scale = window?.backingScaleFactor ?? 2
        model.viewResized(
            pixelWidth: Int(bounds.width * scale),
            pixelHeight: Int(bounds.height * scale),
            scale: Double(scale)
        )
    }

    private func show(_ surface: IOSurface) {
        layer?.contents = surface
        refreshPointer()
    }

    isolated deinit {
        // Never left on for the whole Mac by a view that is gone (a tab closed while a password was asked).
        SecureInput.set(false, for: ObjectIdentifier(model))
        model.safety.secureInputHeld = false
        displayLink?.invalidate()
        windowObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }
}
