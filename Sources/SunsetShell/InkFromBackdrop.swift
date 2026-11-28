package import SwiftUI

/// The content with `BackdropInk`, as a type the app can name.
package struct InkFromBackdrop<Content: View>: View {
    let enabled: Bool
    let content: Content

    package var body: some View {
        content.modifier(BackdropInk(enabled: enabled))
    }
}
