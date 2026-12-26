import SunsetPane
import SunsetShell
import SunsetShellModel
import SunsetWebModel
import SwiftUI

/// A peek over a kept page (`docs/design/0010-peek-overlay.md`): the peeked page in a card over the pane, letterboxed,
/// the kept page blurred in the margin; Close and Open in Today above the card. A swipe back tracks 1:1 with the fingers
/// (rubber-banded via `PeekRules.followed`), smoothly springs back if cancelled, and glides away on dismiss.
struct PeekOverlay: View {
    let tabs: TabsModel
    let pane: PaneID
    let peek: any PaneContent
    let size: CGSize
    let context: PaneViewContext
    /// The pane's own corner radius: the card's is concentric with it.
    let cornerRadius: CGFloat

    var body: some View {
        let margin = PeekRules.margin(for: size)
        let progress = max(0, min(1, tabs.peekSwipes[pane] ?? 0))
        let followed = PeekRules.followed(progress * size.width)
        let swipeScale = 1 - progress * Design.Peek.swipeScaleDrop
        ZStack(alignment: .topLeading) {
            // The kept page under it, blurred as under the address bar; a click there closes the peek.
            Rectangle()
                .fill(.regularMaterial)
                .opacity(1 - progress * Design.Peek.blurFade)
                .contentShape(.rect)
                .onTapGesture { close() }
            VStack(spacing: 0) {
                controls
                    .frame(height: max(margin, Design.Peek.controlsHeight))
                card
            }
            .padding([.horizontal, .bottom], margin)
            .scaleEffect(swipeScale, anchor: .center)
            .offset(x: followed)
            .opacity(1 - progress * Design.Peek.cardFade)
            // Trackpad swipe frames arrive at 120 Hz; disable implicit animation during active drag so motion stays 1:1.
            .transaction { if progress > 0 { $0.animation = nil } }
        }
        .frame(width: size.width, height: size.height)
        .onExitCommand { close() }
        .transition(
            .asymmetric(
                insertion: .opacity
                    .combined(with: .scale(scale: Design.Peek.growFrom))
                    .combined(with: .offset(y: Design.Peek.riseOffset)),
                removal: .opacity
                    .combined(with: .scale(scale: Design.Peek.growFrom))
                    .combined(with: .offset(y: Design.Peek.riseOffset * 0.6))
            )
        )
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: max(cornerRadius, Design.Peek.minimumRadius), style: .continuous)
        return Group {
            if let making = peek as? any PaneViewMaking {
                making.makeView(context)
            } else {
                Color.clear
            }
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(.separator, lineWidth: Design.Peek.edge) }
        .shadow(
            color: .black.opacity(Design.Peek.shadow.opacity),
            radius: Design.Peek.shadow.radius,
            y: Design.Peek.shadow.y
        )
    }

    private var controls: some View {
        HStack(spacing: Design.Space.s) {
            glass("xmark", help: "Close Peek") { close() }
            Text(peek.title)
                .font(Design.Text.secondary)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: Design.Space.s)
            glass("arrow.up.left.and.arrow.down.right", help: "Open in Today") {
                withAnimation(Design.Peek.expandAnimation) { tabs.expandPeek(over: pane) }
            }
        }
    }

    private func glass(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: Design.Symbol.row, weight: Design.Symbol.weight))
                .frame(width: Design.Peek.button, height: Design.Peek.button)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular, in: Circle())
        .help(help)
        .accessibilityLabel(help)
    }

    private func close() {
        withAnimation(Design.Peek.dismissAnimation) { tabs.closePeek(over: pane, stopImmediately: false) }
    }
}
