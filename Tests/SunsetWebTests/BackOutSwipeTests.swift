import CoreFoundation
import Testing

@testable import SunsetWeb

/// The swipe a tab a link opened takes when it has no history: sideways, towards back; any other scroll is the page's.
@Suite("The swipe that backs out of a tab a link opened")
struct BackOutSwipeTests {
    @Test func `sideways towards back is the swipe, anything else is not`() {
        #expect(SunsetWebView.isBackSwipe(deltaX: 12, deltaY: 1))
        #expect(!SunsetWebView.isBackSwipe(deltaX: -12, deltaY: 1), "towards forward")
        #expect(!SunsetWebView.isBackSwipe(deltaX: 6, deltaY: 4), "more down than sideways")
        #expect(!SunsetWebView.isBackSwipe(deltaX: 0, deltaY: 12), "a scroll down")
    }
}
