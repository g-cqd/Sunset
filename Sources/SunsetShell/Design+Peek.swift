import SwiftUI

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
        package static let blurFade = 0.5
        package static let cardFade = 0.4
        /// The card's edge.
        package static let edge = 0.5
        /// The card's shadow: a popover's, larger, as the card is.
        package static let shadow = Shadow(opacity: 0.25, radius: 18, y: 6)
        /// A peek grows in from a little smaller.
        package static let growFrom = 0.97
    }
}
