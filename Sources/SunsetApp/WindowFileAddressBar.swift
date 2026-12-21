import SunsetShell
import SwiftUI

/// Floating window address bar for local file panes when `addressPlace == .window` and the built-in tab bar is off,
/// matching `WindowAddressBar`'s edge-reveal geometry so local files show their path in every address-bar layout.
struct WindowFileAddressBar: View {
    let file: LocalFileAddress
    let tabs: TabsModel
    let atTop: Bool
    let card: PaneCardShape?
    var inset = Design.Space.m
    var onOut: (Bool) -> Void = { _ in }
    @State private var shown = false
    @State private var hovering = false

    var body: some View {
        let frame = card?.frame
        let slide = BarGroupSlide.transition(atTop: atTop, inset: inset)
        ZStack(alignment: atTop ? .top : .bottom) {
            Color.clear
            Color.clear
                .frame(height: 6)
                .contentShape(.rect)
                .onHover { inside in if inside { shown = true } }
            GlassEffectContainer(spacing: Design.Space.m) {
                HStack(spacing: Design.Space.m) {
                    if shown {
                        FileAddressField(file: file, tabs: tabs)
                            .frame(maxWidth: Design.Width.commandBar)
                            .transition(slide)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .barGroupBlurs()
            .padding(inset)
            .onHover { inside in
                hovering = inside
                if !inside { shown = false }
            }
        }
        .frame(width: frame?.width, height: frame?.height)
        .containerShape(cardShape)
        .clipShape(cardShape)
        .offset(x: frame?.minX ?? 0, y: frame?.minY ?? 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(BarGroupSlide.animation, value: shown)
        .onChange(of: shown, initial: true) { _, now in onOut(now) }
        .onDisappear { onOut(false) }
    }

    private var cardShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(cornerRadii: card?.radii ?? RectangleCornerRadii(), style: .continuous)
    }
}
