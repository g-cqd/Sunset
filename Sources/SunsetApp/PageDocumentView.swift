import MarkdownLookKit
import SunsetConfig
import SunsetDocuments
import SunsetHost
import SunsetMarkdown
import SunsetRuntime
import SunsetShell
import SunsetWeb
import SwiftUI

/// A page document (HTML, XHTML, SVG) drawn by WebKit (`DocumentContent.pageView`): its text drawn again a moment after
/// the last keystroke, its links opened as a document's are.
///
/// The underlying `LocalPageSession` is retained on `DocumentContent` and parked across tab/Space switches so switching
/// away and returning never unloads or reloads the local HTML/SVG page.
struct PageDocumentView: View {
    @Environment(\.runtime) private var runtime
    let content: DocumentContent
    /// The text drawn: the editor's, a moment after it last changed.
    @State private var drawn: String?
    /// Mirrors `session.folderChanges` so SwiftUI updates when a sibling asset in the folder changes.
    @State private var folderChanges = 0

    /// How long the text rests before it is drawn again.
    private static let rest = Duration.milliseconds(250)

    private var session: LocalPageSession {
        if let existing = content.retainedPageHost as? LocalPageSession {
            return existing
        }
        let created = LocalPageSession(onLink: { [weak content] url in content?.open(link: url) })
        content.retainedPageHost = created
        let previousStop = content.onStop
        content.onStop = {
            previousStop()
            created.stop()
        }
        return created
    }

    var body: some View {
        let source = content.document.source
        let activeSession = session
        LocalPageView(
            text: drawn ?? source.text,
            file: content.file,
            allowsNetwork: AppConfiguration.shared.configuration.documents.pagesReachNetwork,
            folderChanges: max(folderChanges, activeSession.folderChanges),
            session: activeSession,
            onLink: { content.open(link: $0) }
        )
        .onAppear {
            folderChanges = activeSession.folderChanges
        }
        .task(id: content.file) {
            guard let folder = content.file?.deletingLastPathComponent() else { return }
            let watcher = FileWatcher(path: folder.path)
            watcher.start()
            defer { watcher.stop() }
            for await _ in watcher.changes {
                activeSession.folderChanges += 1
                folderChanges = activeSession.folderChanges
            }
        }
        .task(id: source.revision) {
            guard drawn != nil else {
                drawn = source.text
                return
            }
            guard await runtime.sleep(for: Self.rest) else { return }
            drawn = source.text
        }
        .simultaneousGesture(TapGesture().onEnded { content.onFocusRequest() })
    }
}
