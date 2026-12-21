import AppKit
import Foundation
import MarkdownLookKit
import SunsetDocuments
import SunsetPane
import Testing

@testable import SunsetMarkdown

/// What a document pane opens, and what it asks of the page.
extension DocumentContentTests {
    @Test func `an empty document opens as source, ready to type; one with text opens rendered`() throws {
        #expect(try content(try file("empty.md", "")).mode == .source)
        #expect(try content(try file("full.md", "# Full\n")).mode == .rendered)
        #expect(try content(try file("asked.md", ""), mode: "rendered").mode == .rendered, "what was saved is kept")
    }

    @Test func `Show Beside opens the other view of the same document`() throws {
        let pane = try content(try file("b.md", "# B\n"))
        var opened: [DocumentOpening] = []
        var places: [LinkPlace] = []
        pane.onOpen = {
            opened.append($0)
            places.append($1)
        }
        pane.showBeside()
        #expect(places == [.beside], "Show Beside is beside")
        guard case .document(let other) = try #require(opened.first) else {
            Issue.record("a document pane is opened")
            return
        }
        #expect(other.document === pane.document && other.mode == .source && pane.mode == .rendered)
        #expect(pane.document.paneCount == 2)
        let text = try content(try file("b.txt", "text\n"))
        text.onOpen = { opening, _ in opened.append(opening) }
        text.showBeside()
        #expect(opened.count == 1, "a text file has one view")
        other.stop()
        pane.stop()
        text.stop()
    }

    /// A link opened in a split; now in a new tab unless `documents.linksOpen` or the keys say otherwise.
    @Test func `a link opens in a new tab by default, beside when set or with Option: a page, a document, mail`() throws
    {
        let pane = try content(try file("links.md", "[a](other.md)\n"))
        _ = try file("other.md", "# Other\n")
        var opened: [DocumentOpening] = []
        var places: [LinkPlace] = []
        pane.onOpen = {
            opened.append($0)
            places.append($1)
        }
        let web = try #require(URL(string: "https://example.org/a"))
        let mail = try #require(URL(string: "mailto:me@example.org"))
        pane.open(link: web, modifiers: [])
        pane.open(link: URL(fileURLWithPath: root + "/other.md"), modifiers: [])
        pane.open(link: mail, modifiers: [])
        pane.open(link: URL(fileURLWithPath: root), modifiers: [])
        #expect(opened.count == 4 && places == [.tab, .tab, .tab, .tab])
        pane.open(link: web, modifiers: [.option])
        pane.documents.look.linksBeside = true
        pane.open(link: web, modifiers: [])
        pane.open(link: web, modifiers: [.command])
        #expect(places.suffix(3) == [.beside, .beside, .backgroundTab])
        if case .web(let url) = opened[0] { #expect(url == web) } else { Issue.record("a page") }
        if case .document(let other) = opened[1] {
            #expect(other.title == "other.md" && other.document !== pane.document)
            other.stop()
        } else {
            Issue.record("a document")
        }
        if case .system(let url) = opened[2] { #expect(url == mail) } else { Issue.record("the system") }
        if case .system = opened[3] {} else { Issue.record("a folder is the Finder's") }
        #expect(pane.base == URL(fileURLWithPath: root, isDirectory: true))

        // Hostile non-safe schemes and `.app` bundles must never dispatch to `.system` (CWE-78 / CWE-284).
        let before = opened.count
        let appBundle = URL(fileURLWithPath: root + "/Fake.app")
        try FileManager.default.createDirectory(at: appBundle, withIntermediateDirectories: true)
        pane.open(link: appBundle, modifiers: [])
        pane.open(link: try #require(URL(string: "ssh://attacker.example")), modifiers: [])
        pane.open(link: try #require(URL(string: "smb://attacker.example/share")), modifiers: [])
        #expect(opened.count == before, "bundles and unsafe URL schemes are refused")
        pane.stop()
    }

    @Test func `the page is made for a pane that shows it rendered on screen, and let go with the last such pane`()
        throws
    {
        let pane = try content(try file("p.md", "# P\n\ntext\n"))
        let page = pane.document.page
        #expect(page.made == 0, "not shown yet")
        pane.setState(focused: true, visible: true)
        #expect(page.made == 1 && page.shown.rows.count == 2)
        pane.setState(focused: false, visible: false)
        #expect(page.shown.rows.count == 2, "kept for when the tab comes back")
        pane.toggleMode()
        #expect(page.shown.rows.isEmpty, "source only: no page is held")
        pane.toggleMode()
        pane.setState(focused: true, visible: true)
        #expect(page.made == 2)
        pane.stop()
        #expect(page.shown.rows.isEmpty)
    }

    /// The block changed on both sides is a conflict the pane shows, answered there; the whole file can still be taken
    /// instead.
    @Test func `a block changed here and on disk is kept as it is here until the person says, or takes the file`()
        throws
    {
        let path = try file("c.md", "disk\n")
        let pane = try content(path)
        type("mine\n", into: pane)
        try "theirs\n".write(toFile: path, atomically: true, encoding: .utf8)
        pane.document.checkFile()
        #expect(pane.document.conflicts.count == 1 && pane.document.source.text == "disk\nmine\n")
        pane.document.resolve(try #require(pane.document.conflicts.first).id, keeping: .mine)
        #expect(pane.document.conflicts.isEmpty && pane.isEdited)
        try "theirs again\n".write(toFile: path, atomically: true, encoding: .utf8)
        pane.document.checkFile()
        #expect(pane.document.conflicts.map(\.theirs) == ["theirs again\n"])
        pane.document.reloadFromDisk()
        #expect(pane.document.conflicts.isEmpty && !pane.isEdited && pane.document.source.text == "theirs again\n")
        pane.stop()
    }

    @Test func `bigger and smaller text, in both views, within bounds`() throws {
        let pane = try content(try file("z.md", "text\n"))
        pane.zoom(by: 1)
        #expect(pane.document.source.settings.textSize == 14 && pane.fontSize == 14)
        for _ in 0 ..< 30 { pane.zoom(by: 1) }
        #expect(pane.document.source.settings.textSize == 20 && pane.fontSize == 20)
        pane.resetZoom()
        #expect(pane.document.source.settings.textSize == 13 && pane.fontSize == 13)
        pane.stop()
    }
}
