package import SwiftUI

extension View {
    /// Its text in the ink that reads on what is behind it (`BackdropInk`), when `enabled`.
    package func inkFromBackdrop(_ enabled: Bool) -> InkFromBackdrop<Self> {
        InkFromBackdrop(enabled: enabled, content: self)
    }
}
