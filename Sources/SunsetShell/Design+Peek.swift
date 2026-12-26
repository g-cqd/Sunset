package import SwiftUI

extension Design {
    /// A peek over a kept page (`docs/design/0010-peek-overlay.md`).
    package enum Peek {
        /// The card's corner radius, at least.
        package static let minimumRadius = 10.0
        /// The strip above the card for its buttons, at least.
        package static let controlsHeight = 36.0
        /// A button's circle.
        package static let button = 26.0
        /// How much of the kept page's blur goes as a swipe closes the peek, and of the card's opacity.
        package static let blurFade = 0.55
        package static let cardFade = 0.35
        /// Subtle scale reduction as a dismiss swipe progresses.
        package static let swipeScaleDrop = 0.035
        /// The card's edge.
        package static let edge = 0.5
        /// The card's shadow: a popover's, larger, as the card is.
        package static let shadow = Shadow(opacity: 0.25, radius: 18, y: 6)
        /// A peek grows in from a little smaller and rises softly into place.
        package static let growFrom = 0.955
        package static let riseOffset = 14.0
        /// Spring animations tuned for crisp, interruptible peek transitions.
        package static let appearAnimation = Animation.spring(duration: 0.30, bounce: 0.08)
        package static let dismissAnimation = Animation.spring(duration: 0.24, bounce: 0)
        package static let expandAnimation = Animation.spring(duration: 0.30, bounce: 0.06)
        /// How long deferred teardown waits so the exit transition finishes while the peek's web view is still composited.
        package static let teardownDelay = Duration.milliseconds(280)
    }
}
