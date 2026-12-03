import AppKit
import SunsetShell
import SunsetShellModel
import SwiftUI

/// Where a page's address goes, for a file only looked at (a PDF, a picture, a sound or a film): its path, as a page's
/// field shows its address, cut in its middle when it is long. Copy Path and Show in Finder at its end under the pointer;
/// a click opens the command bar in its place, as the field does over a terminal (an address or a search typed there
/// opens in a new tab).
struct FileAddressField: View {
    let file: FileViewContent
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
