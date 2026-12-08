import SunsetPane
import SunsetShell
import SunsetShellModel
import SunsetWebModel
import SwiftUI

/// A peek over a kept page (`docs/design/0010-peek-overlay.md`): the peeked page in a card over the pane, letterboxed,
/// the kept page blurred in the margin; Close and Open in Today above the card. A swipe back moves the card with the
/// fingers, less and less the further it goes.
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
        let progress = tabs.peekSwipes[pane] ?? 0
        let followed = PeekRules.followed(progress * size.width)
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
            .offset(x: followed)
            .opacity(1 - progress * Design.Peek.cardFade)
        }
        .frame(width: size.width, height: size.height)
        .onExitCommand { close() }
        .transition(.opacity.combined(with: .scale(scale: Design.Peek.growFrom)))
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
                withAnimation(.smooth) { tabs.expandPeek(over: pane) }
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
        withAnimation(.smooth) { tabs.closePeek(over: pane) }
    }
}
