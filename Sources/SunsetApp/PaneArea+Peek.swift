import SunsetPane
import SunsetShell
import SunsetShellModel
import SwiftUI

extension PaneArea {
    /// The peek over a kept pane, when one is open (`PeekOverlay`).
    /// Driven by an explicit animated container so insertion, dismissal, and replacement transitions run smoothly.
    @ViewBuilder
    func peekOverlay(over pane: PaneID, item: Workspace.Item, size: CGSize, radius: CGFloat) -> some View {
        let peek = tabs.peek(over: pane)
        ZStack {
            if let peek {
                PeekOverlay(
                    tabs: tabs,
                    pane: pane,
                    peek: peek,
                    size: size,
                    context: PaneViewContext(
                        focused: pane == item.focused,
                        translucent: false,
                        optionAsMeta: optionAsMeta
                    ),
                    cornerRadius: radius
                )
                .id(ObjectIdentifier(peek))
            }
        }
        .animation(
            peek == nil ? Design.Peek.dismissAnimation : Design.Peek.appearAnimation,
            value: peek.map(ObjectIdentifier.init)
        )
    }
}
