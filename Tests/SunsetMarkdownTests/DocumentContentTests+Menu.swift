import Foundation
import MarkdownLookKit
import SunsetDocuments
import SunsetShell
import Testing

@testable import SunsetMarkdown

/// A document's tab menu offers to show the page beside the source, or the source beside the page, and Reveal in Finder
/// when opened from disk (t365).
extension DocumentContentTests {
    @Test
    func `a document's tab menu shows the other view in place or beside, and Reveal in Finder for external files`()
        throws
    {
        let rendered = try content(try file("menu.md", "# Menu\n"))
        #expect(
            rendered.menuActions.map(\.title) == [
                "Show Source", "Show Source Beside", "Reveal in Finder", "Export\u{2026}"
            ]
        )
        let source = try content(try file("menu2.md", "# Menu\n"), mode: "source")
        #expect(
            source.menuActions.map(\.title) == [
                "Show Rendered", "Show Rendering Beside", "Reveal in Finder", "Export\u{2026}"
            ]
        )
        let text = try content(try file("plain.txt", "plain\n"))
        #expect(text.menuActions.map(\.title) == ["Reveal in Finder", "Export\u{2026}"])
        rendered.menuActions.first?.run()
        #expect(rendered.mode == .source)

        // Internal stored documents have no external file on disk, so no Reveal in Finder.
        let stored = DocumentContent(
            document: documents.open(.stored(UUID())),
            mode: .rendered,
            documents: documents
        )
        #expect(stored.externalFileURL == nil)
        #expect(stored.menuActions.map(\.title) == ["Show Source", "Show Source Beside", "Export\u{2026}"])
    }

    /// A document kept in Sunset leaves it as a file of the person's: its text as it is now, named by its title with its
    /// kind's extension; it stays in Sunset (the owner, 2026-12-07).
    @Test func `a stored document exports its text as it is now, named by its title`() throws {
        let stored = DocumentContent(document: documents.open(.stored(UUID())), mode: .source, documents: documents)
        let storage = stored.document.source.storage
        storage.replaceCharacters(in: NSRange(location: 0, length: storage.length), with: "# Tides\n\nunsaved line\n")
        #expect(stored.exportName == "Tides.md")
        let target = FileManager.default.temporaryDirectory.appending(path: "export-\(UUID().uuidString).md")
        defer { try? FileManager.default.removeItem(at: target) }
        try stored.export(to: target)
        #expect(try String(contentsOf: target, encoding: .utf8) == "# Tides\n\nunsaved line\n")
        let fromDisk = try content(try file("notes.md", "# Notes\n"))
        #expect(fromDisk.exportName == "notes.md", "a file keeps its own name")
    }
}
