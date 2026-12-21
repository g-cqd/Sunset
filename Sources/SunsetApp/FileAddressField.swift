import AppKit
import SunsetMarkdown
import SunsetPane
import SunsetShell
import SunsetShellModel
import SwiftUI

/// Address metadata for any local file shown in a pane — both looked-at media/PDFs (`FileViewContent`)
/// and file-backed documents (`DocumentContent`: HTML, SVG, Markdown, Mermaid, source text).
struct LocalFileAddress: Equatable {
    let identity: ObjectIdentifier
    let path: String
    let url: URL
    let symbol: String

    @MainActor static func from(_ content: (any PaneContent)?) -> Self? {
        if let file = content as? FileViewContent {
            return LocalFileAddress(
                identity: ObjectIdentifier(file),
                path: file.path,
                url: file.url,
                symbol: file.symbol
            )
        }
        if let doc = content as? DocumentContent, let url = doc.file {
            let symbol =
                switch doc.glyph {
                    case .symbol(let name): name
                    default: PaneDescriptor.documentSymbol
                }
            return LocalFileAddress(
                identity: ObjectIdentifier(doc),
                path: url.path,
                url: url,
                symbol: symbol
            )
        }
        return nil
    }
}

/// Where a page's address goes, for any local file pane (HTML, SVG, Markdown, source text, PDF, picture, sound or film):
/// its path, as a page's field shows its address, cut in its middle when it is long. Copy Path and Show in Finder at its
/// end under the pointer; a click opens the command bar in its place, as the field does over a terminal.
struct FileAddressField: View {
    let file: LocalFileAddress
    let tabs: TabsModel
    @State private var hovering = false

    /// The path, the home folder written `~`.
    static func shown(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }

    var body: some View {
        HStack(spacing: Design.Optical.fieldGlyphToText) {
            Image(systemName: file.symbol)
                .frame(width: Design.Size.glyphFrame)
                .foregroundStyle(.secondary)
            Text(Self.shown(file.path))
                .lineLimit(1)
                .truncationMode(.middle)
                .help(file.path)
            Spacer(minLength: 0)
            if hovering {
                FeedbackGlyphButton(symbol: "doc.on.doc", help: "Copy Path") { copyPath() }
                RowGlyphButton(symbol: "folder", help: "Show in Finder") { showInFinder() }
            }
        }
        .contentShape(.rect)
        .onTapGesture { if tabs.bar == nil { tabs.toggleBar() } }
        .inkedContextMenu {
            Button("Copy Path") { Feedback.give(copyPath()) }
            Button("Show in Finder") { showInFinder() }
        }
        .keptHover($hovering)
        .animation(.easeOut(duration: 0.15), value: hovering)
        .fieldSurface(dark: false)
        // Under the command bar while it is open here: its field takes this place.
        .opacity(tabs.bar?.inSidebar == true ? 0 : 1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Path: \(file.path)")
    }

    private func copyPath() -> ActionFeedback {
        Clipboard.copy(file.path, what: "Copied the path")
    }

    private func showInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([file.url])
    }
}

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
