import AVKit
import Observation
import SunsetPane
import SunsetShell
import SwiftUI

/// A file only looked at (a PDF, a picture, a sound or a film) as the content of a pane: drawn by the system's own viewer
/// for it (`FileViewer`). It has no text to edit; the file stays where it is.
@MainActor @Observable
final class FileViewContent: PaneContent, PaneViewMaking {
    static let kind = PaneDescriptor.fileViewKind

    let path: String
    let viewed: FileViewed
    @ObservationIgnored var onExit: () -> Void = {}
    @ObservationIgnored var onFocusRequest: () -> Void = {}
    /// The system's viewer, made the first time the pane is shown and kept until it closes: a tab hidden and shown again
    /// finds the file as it left it (scrolled, zoomed, played to where it was), never read again.
    @ObservationIgnored private var made: NSView?

    /// The viewer a saved descriptor names; nil when it names no file only looked at.
    init?(_ descriptor: PaneDescriptor) {
        guard let path = descriptor.state["file"],
            let viewed = FileViewed(extension: (path as NSString).pathExtension)
        else { return nil }
        self.path = path
        self.viewed = viewed
    }

    var url: URL {
        URL(fileURLWithPath: path)
    }

    // MARK: PaneContent

    var title: String {
        (path as NSString).lastPathComponent
    }
    var detail: String? {
        (path as NSString).deletingLastPathComponent
    }
    var glyph: PaneGlyph {
        .symbol(symbol)
    }
    /// Its kind's symbol: its tab's, and its path field's.
    var symbol: String {
        switch viewed {
            case .pdf: "doc.richtext"
            case .picture: "photo"
            case .media: "play.rectangle"
        }
    }
    var progress: Double? {
        nil
    }
    var closeWarning: String? {
        nil
    }
    var searchTerms: [String] {
        [title, path]
    }
    var descriptor: PaneDescriptor {
        PaneDescriptor(kind: Self.kind, state: ["file": path, "title": title])
    }

    /// The viewer, made the first time it is asked for.
    var viewer: NSView {
        if let made { return made }
        let view = FileViewer.make(url: url, viewed: viewed)
        made = view
        return view
    }

    /// A sound or a film pauses while its tab is hidden, where it was.
    private var player: AVPlayer? {
        (made as? AVPlayerView)?.player
    }

    func setState(focused: Bool, visible: Bool) {
        if !visible { player?.pause() }
    }

    func stop() {
        player?.pause()
        made?.removeFromSuperview()
        made = nil
    }

    func makeView(_ context: PaneViewContext) -> AnyView {
        AnyView(
            KeptView(viewer)
                .padding(.top, context.topInset)
                .paneBackdrop(context.backdrop)
                .simultaneousGesture(TapGesture().onEnded { [weak self] in self?.onFocusRequest() })
        )
    }
}
