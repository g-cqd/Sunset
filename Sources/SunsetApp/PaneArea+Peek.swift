import SunsetPane
import SunsetShell
import SunsetShellModel
import SwiftUI

extension PaneArea {
    /// The peek over a kept pane, when one is open (`PeekOverlay`).
    @ViewBuilder
    func peekOverlay(over pane: PaneID, item: Workspace.Item, size: CGSize, radius: CGFloat) -> some View {
        if let peek = tabs.peek(over: pane) {
            PeekOverlay(
                tabs: tabs,
                pane: pane,
                peek: peek,
                size: size,
                context: PaneViewContext(focused: pane == item.focused, translucent: false, optionAsMeta: optionAsMeta),
                cornerRadius: radius
            )
        }
    }
}
