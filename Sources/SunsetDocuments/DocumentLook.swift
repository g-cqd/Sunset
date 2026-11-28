public import MarkdownLookKit
public import Observation

/// How documents look, from the settings: what source and rendered panes read, so a change shows at once.
@MainActor
@Observable
public final class DocumentLook {
    /// A heading's text at the page's size for its level (`documents.largerHeadings`).
    public var largerHeadings = true
    /// A plain click on a link opens it beside the document, not in a new tab (`documents.linksOpen`).
    public var linksBeside = false
    /// A file that can be drawn opens as its source (`documents.opensAs`); by default it opens drawn.
    public var opensSource = false
    /// The scheme documents are drawn in when it is not their window's (`appearance.contentFollows` off while Sunset's
    /// scheme is forced): the system's, dark or not. Nil: their window's.
    public var drawnDark: Bool?
    /// Markdown rendering settings (`documents.*`), mirrored to `OpenDocument.source.settings` and to the shared
    /// Quick Look preferences domain.
    public var viewer = ViewerSettings()

    public init() {}
}
