package import SwiftUI

extension View {
    /// Its text in the ink that reads on what is behind it (`BackdropInk`), when `enabled`; a change of ink takes
    /// `animation`.
    package func inkFromBackdrop(_ enabled: Bool, animation: Animation? = nil) -> InkFromBackdrop<Self> {
        InkFromBackdrop(enabled: enabled, animation: animation, content: self)
    }
}
