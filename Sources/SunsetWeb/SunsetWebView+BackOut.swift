import AppKit

/// A swipe back in a tab a link opened, before it went anywhere: WebKit's own swipe has nothing to go back to and does
/// nothing, so the view tracks it, and when it goes through the tab is closed and its opener's page shown again (the
/// owner, 2026-12-07). Taken only then: with history, or in any other tab, the swipe is WebKit's.
extension SunsetWebView {
    /// Whether `event` starts a swipe this view takes: a trackpad scroll beginning sideways towards back, with nothing to go
    /// back to, in a tab that can back out.
    func startsBackOut(_ event: NSEvent) -> Bool {
        guard event.phase == .began, NSEvent.isSwipeTrackingFromScrollEventsEnabled,
            Self.isBackSwipe(deltaX: event.scrollingDeltaX, deltaY: event.scrollingDeltaY)
        else { return false }
        return !pageNavState().canGoBack && canBackOut()
    }

    /// Sideways, and towards back (left to right on the trackpad).
    static func isBackSwipe(deltaX: CGFloat, deltaY: CGFloat) -> Bool {
        deltaX > 0 && abs(deltaX) > abs(deltaY) * 2
    }

    /// Follows the swipe to its end; backs out when it went through.
    func trackBackOut(_ event: NSEvent) {
        var done = false
        event.trackSwipeEvent(
            options: [.lockDirection, .clampGestureAmount],
            dampenAmountThresholdMin: 0,
            max: 1
        ) { [weak self] _, phase, isComplete, _ in
            guard !done, isComplete else { return }
            done = true
            if phase == .ended { self?.onBackOut() }
        }
    }
}
