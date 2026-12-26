import AppKit
import WebKit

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
        // Check `self.canGoBack` directly alongside `pageNavState().canGoBack` so a restored/pinned tab
        // with live WebKit history never gets its back-swipe intercepted by back-out.
        return !canGoBack && !pageNavState().canGoBack && canBackOut()
    }

    /// Sideways, and towards back (left to right on the trackpad). Of the two numbers only: off the main actor too.
    nonisolated static func isBackSwipe(deltaX: CGFloat, deltaY: CGFloat) -> Bool {
        deltaX > 0 && abs(deltaX) > abs(deltaY) * 2
    }

    /// Follows the swipe to its end; backs out when it went through.
    /// Streams AppKit's smooth cancellation frames (`amount` easing back toward 0) rather than snapping to 0 on the
    /// first `.cancelled` tick, so a cancelled peek swipe glides back smoothly instead of jumping.
    func trackBackOut(_ event: NSEvent) {
        var done = false
        event.trackSwipeEvent(
            options: [.lockDirection, .clampGestureAmount],
            dampenAmountThresholdMin: 0,
            max: 1
        ) { [weak self] amount, phase, isComplete, _ in
            guard !done else { return }
            let clamped = max(0, min(1, Double(amount)))
            if isComplete {
                done = true
                if phase == .ended {
                    self?.onBackOut()
                } else {
                    self?.onBackOutProgress(0)
                }
            } else {
                self?.onBackOutProgress(clamped)
            }
        }
    }
}
