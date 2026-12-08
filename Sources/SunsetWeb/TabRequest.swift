package import Foundation

/// What a page asks of the window's tabs, which answer (`WebContent.tabRequest`, set by the app).
package enum TabRequest: Equatable {
    /// Whether a swipe back with nothing to go back to closes the tab (or the peek) for its opener's.
    case canBackOut
    /// Doing it.
    case backOut
    /// How far such a swipe has gone, 0 to 1: a peek follows it.
    case backOutProgress(Double)
    /// A click on a link opening `URL` in the page: whether it opens as a peek over the page instead (and doing it).
    case peek(URL)
}
