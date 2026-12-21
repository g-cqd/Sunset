package import SunsetShellModel
package import SwiftUI

extension View {
    /// The alert while `isPresented`, in Sunset's look, presented as a real macOS sheet so it gets
    /// macOS's native sheet surface, shadow, and window-level layout instead of being drawn
    /// transparent or clipped inside a `Form`, `Section`, or pane overlay.
    package func sunsetAlert(
        isPresented: Binding<Bool>,
        _ alert: @autoclosure @escaping () -> SunsetAlert,
        answer: @escaping (Int) -> Void
    ) -> some View {
        sheet(isPresented: isPresented) {
            SunsetAlertView(alert: alert()) { index in
                SunsetAlertPress.press(index, isPresented: isPresented, answer: answer)
            }
        }
    }

    /// The alert while `item` is set, as `.alert(item:)`: `item` is cleared when a button is pressed, after `answer` has
    /// had it. Presented as a real macOS sheet so it is never transparent or clipped to a child container.
    package func sunsetAlert<Item>(
        item: Binding<Item?>,
        _ alert: @escaping (Item) -> SunsetAlert,
        answer: @escaping (Item, Int) -> Void
    ) -> some View {
        let presented = Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
        return sheet(isPresented: presented) {
            if let shown = item.wrappedValue {
                SunsetAlertView(alert: alert(shown)) { index in
                    answer(shown, index)
                    presented.wrappedValue = false
                }
            }
        }
    }
}
