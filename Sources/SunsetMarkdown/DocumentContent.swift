internal import Foundation
package import MarkdownLookKit
package import Observation
package import SunsetDocuments
package import SunsetPane
package import SunsetShell
package import SwiftUI

/// A document in a pane: Markdown or a Mermaid diagram drawn natively, a page (HTML, SVG) drawn by WebKit, or shown as
/// source; any other text as source. The pane
/// holds no text: it is a view of the app's one `OpenDocument` for the file, so a second pane on the same file shows the
/// same text, edits and undo history.
@MainActor @Observable
package final class DocumentContent: PaneContent, PaneViewMaking {
    /// The size it was last drawn at, and on what: its picture is made at that size.
    @ObservationIgnored var drawnSize = CGSize.zero
    @ObservationIgnored var backdrop = PaneBackdrop.black
    /// Its last picture: for its tab's hover card, and a window that shows it while another draws it.
    package private(set) var picture: CGImage?

    /// Pictured as it is: the page drawn again from its rows (rendered), or its first lines (source), at the size it was last
    /// drawn, on its backdrop. Drawn from the document, not from the window, so that nothing over it (the hover card itself)
    /// is pictured (previews were nested in previews).
    package func takePicture() {
        guard drawnSize.width > 0, drawnSize.height > 0, document.problem != .notText, document.problem != .unreadable
        else { return }
        let page = DocumentPicture(content: self, size: drawnSize).paneBackdrop(backdrop)
        let renderer = ImageRenderer(content: page)
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2
        picture = renderer.cgImage
    }

    package static let kind = PaneDescriptor.documentKind

    package let document: OpenDocument
    package private(set) var mode: DocumentMode
    /// The size of the source editor's text; the page's is the document's (`settings.textSize`), and they move together.
    package private(set) var fontSize = Double(ViewerSettings.defaultTextSize)
    /// Why the last save did not happen, until it is dismissed or a save does.
    package var failure: String?
    /// The conflict this pane is on (its id), while it waits for an answer.
    package internal(set) var shownConflict: Int?
    /// Counts each time a conflict is to be brought into view: the views follow it.
    package internal(set) var reveal = 0
    /// The handle on this pane's editor: its focus, and later its commands.
    @ObservationIgnored package let proxy = MarkdownEditorProxy()
    @ObservationIgnored package var onExit: () -> Void = {}
    @ObservationIgnored package var onFocusRequest: () -> Void = {}
    /// Something the session keeps has changed (which view).
    @ObservationIgnored package var onChange: () -> Void = {}
    /// Invoked once when this pane is permanently closed (`stop()`), allowing WebKit page hosts to tear down.
    @ObservationIgnored package var onStop: () -> Void = {}
    /// Persistent renderer host retained across tab/Space switches (e.g., `LocalPageSession` for HTML/SVG).
    @ObservationIgnored package var retainedPageHost: AnyObject?
    /// What it opens, and where (Show Beside: beside; a link: where the keys held and the setting say).
    @ObservationIgnored package var onOpen: (DocumentOpening, LinkPlace) -> Void = { _, _ in }
    @ObservationIgnored let documents: OpenDocuments
    @ObservationIgnored private var isVisible = false
    @ObservationIgnored private var hadFocus = false
    @ObservationIgnored private var stopped = false

    /// The pane a saved descriptor says; nil when it names no document.
    package convenience init?(_ descriptor: PaneDescriptor, documents: OpenDocuments) {
        guard let place = DocumentPlace(state: descriptor.state) else { return nil }
        let wanted = descriptor.state["view"].flatMap(DocumentMode.init(rawValue:))
        self.init(document: documents.open(place), mode: wanted, documents: documents)
    }

    /// A pane on `document`, which the caller has opened for it (it is closed when the pane stops).
    init(document: OpenDocument, mode: DocumentMode?, documents: OpenDocuments) {
        self.document = document
        self.documents = documents
        // With no view asked for: as `documents.opensAs` says; an empty document has nothing to draw, it opens ready to type.
        let source = documents.look.opensSource || document.source.storage.length == 0
        let unasked: DocumentMode = source ? .source : .rendered
        self.mode = document.kind == .text ? .source : (mode ?? unasked)
    }

    /// What brings a pane on the file at `path` back.
    package static func descriptor(file path: String) -> PaneDescriptor {
        PaneDescriptor(kind: kind, state: DocumentPlace.file(path).state)
    }

    // MARK: PaneContent

    package var title: String {
        document.title
    }
    package var detail: String? {
        guard case .file(let path) = document.place else { return nil }
        return (path as NSString).deletingLastPathComponent
    }
    /// Rendered, a page of rich text; as source, a document of text.
    package var glyph: PaneGlyph {
        .symbol(mode == .rendered ? PaneDescriptor.renderedDocumentSymbol : PaneDescriptor.documentSymbol)
    }
    package var progress: Double? {
        nil
    }
    package var isEdited: Bool {
        document.isEdited
    }
    /// Nothing runs in a document: its edits are asked about in a sheet (`unsaved`), not by the red tab of a busy terminal.
    package var closeWarning: String? {
        nil
    }
    package var descriptor: PaneDescriptor {
        var state = document.place.state
        state["view"] = mode.rawValue
        state["title"] = title
        return PaneDescriptor(kind: Self.kind, state: state)
    }

    package func setState(focused: Bool, visible: Bool) {
        guard !stopped else { return }
        // Hidden: pictured while it is still drawn, for its tab's hover card.
        if isVisible, !visible { takePicture() }
        isVisible = visible
        // Another pane took the keyboard: the document saves itself when the setting says so.
        if hadFocus, !focused { document.focusLost() }
        hadFocus = focused
        tellPage()
        if focused, visible, mode == .source { proxy.focus() }
    }

    package func stop() {
        guard !stopped else { return }
        stopped = true
        onStop()
        onStop = {}
        retainedPageHost = nil
        document.page.setInterest(nil, of: self)
        documents.close(document)
    }

    package func makeView(_ context: PaneViewContext) -> AnyView {
        AnyView(DocumentPaneView(content: self, context: context))
    }

    // MARK: The view

    /// Whether the document has a page at all: a text file is source only.
    package var canRender: Bool {
        document.kind != .text
    }

    /// Its page is drawn here from the text (Markdown, Mermaid); a page's (HTML) is drawn by WebKit (`pageView`).
    var hasNativePage: Bool {
        document.kind == .markdown || document.kind == .mermaid
    }

    /// What draws a page document (HTML, XHTML, SVG) rendered: WebKit's view, which the app gives (this module has no
    /// WebKit). Nil: its source.
    package static var pageView: (@MainActor (DocumentContent) -> AnyView)?

    /// From the page to the source and back (Cmd-Shift-E).
    package func toggleMode() {
        guard canRender else { return }
        mode = mode.other
        tellPage()
        onChange()
    }

    /// The page is wanted while this pane shows it: made while it is on screen, kept while its tab is not.
    private func tellPage() {
        document.page.setInterest(mode == .rendered && hasNativePage ? isVisible : nil, of: self)
    }

    /// Bigger or smaller text, in the page and in the source.
    package func zoom(by steps: Int) {
        document.source.settings.textSize += steps
        fontSize = Double(document.source.settings.textSize)
    }

    package func resetZoom() {
        let base = documents.look.viewer.textSize
        document.source.settings.textSize = base
        fontSize = Double(base)
    }
}
