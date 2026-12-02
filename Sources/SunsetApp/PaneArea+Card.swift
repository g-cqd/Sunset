import SunsetMetrics
import SunsetPane
import SunsetShell
import SunsetShellModel
import SwiftUI
import UniformTypeIdentifiers

extension PaneArea {
    /// The focused pane's card, as the pane area draws it.
    func focusedCard(_ item: Workspace.Item, _ frames: [PaneID: CGRect], bounds: CGRect, card: Bool, radius: Double)
        -> PaneCardShape?
    {
        frames[item.focused]
            .map { frame in
                PaneCardShape(
                    frame: frame,
                    radii: TerminalCard.radii(
                        isCard: card,
                        outer: radius,
                        windowCorners: CornerSet.atCorners(of: frame, in: bounds).intersection(windowCorners),
                        layout: layout
                    )
                )
            }
    }

    /// While a Sunset drag is under way, an invisible cover sits above AppKit-backed panes (`WKWebView`, `PDFView`,
    /// `AVPlayerView`, `NSTextView`) that register their own dragging types and would otherwise swallow the drop before
    /// it reached `PaneArea`'s `.onDrop` (t465).
    @ViewBuilder
    func dragShield(frames: [PaneID: CGRect]) -> some View {
        if DragUnderWay.shared.origin != nil {
            Color.clear
                .contentShape(.rect)
                .onDrop(
                    of: [.plainText, .utf8PlainText],
                    delegate: PaneDropDelegate(
                        tabs: tabs,
                        frames: frames,
                        target: $dropTarget,
                        opensWindow: $dropOpensWindow
                    )
                )
        }
    }
}
