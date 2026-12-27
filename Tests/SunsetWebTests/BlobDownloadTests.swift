import AemiTestKit
import Foundation
import Testing
import WebKit

@testable import SunsetWeb
@testable import SunsetWebModel

/// A page that makes a file and downloads it from a `blob:` link, as the advent calendar's Download PNG does: the file is
/// saved with the page's bytes, not opened by the system as a `blob:` address (the owner, 2026-12-07).
@MainActor @Suite("A download from a blob: link", .serialized)
struct BlobDownloadTests {
    /// A 64 by 64 PNG made on a canvas, downloaded through a `blob:` link clicked from script, the link revoked later:
    /// the calendar's own code (the revoke delay is 10 s instead of 1 s so a stalled `@MainActor` under full-suite CI
    /// load does not revoke the `blob:` URL before `decidePolicyFor` adopts the download).
    private static let page = """
        <script>
        const canvas = document.createElement('canvas');
        canvas.width = 64; canvas.height = 64;
        canvas.getContext('2d').fillRect(0, 0, 64, 64);
        canvas.toBlob(blob => {
            const url = URL.createObjectURL(blob);
            const link = document.createElement('a');
            link.href = url; link.download = 'calendar.png';
            (document.body || document.documentElement).appendChild(link);
            link.click();
            setTimeout(() => URL.revokeObjectURL(url), 120000);
        }, 'image/png');
        </script>
        """

    @Test(.timeLimit(.minutes(2 * SanitizerScale.factor)))
    func `is saved with the page's bytes`() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "blob-downloads-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        var settings = WebSettings(applicationName: "Version/26.0 Safari/605.1.15")
        settings.downloadFolder = folder
        settings.askWhereToSave = false
        let server = try EchoServer(pages: ["/calendar": Self.page])
        let page = WebContent(url: nil, settings: settings)
        page.setState(focused: true, visible: true)
        defer { page.stop() }
        let before = Set(DownloadCenter.shared.items.map(ObjectIdentifier.init))
        page.load(try #require(URL(string: "http://127.0.0.1:\(server.port)/calendar")))
        var found: DownloadItem?
        try await waitUntil(timeout: .seconds(90), every: .milliseconds(50), label: "the download ends") {
            found = DownloadCenter.shared.items.first { !before.contains(ObjectIdentifier($0)) && $0.state != .running }
            return found != nil
        }
        let item = try #require(found)
        #expect(item.state == .finished, "\(item.state) \(item.name)")
        let saved = try #require(item.destination)
        let bytes = try Data(contentsOf: saved)
        let start = bytes.prefix(16).map { String(format: "%02x", $0) }.joined()
        #expect(bytes.starts(with: [0x89, 0x50, 0x4E, 0x47]), "a PNG, not \(start)")
        #expect(saved.pathExtension == "png")
    }

    /// The calendar opened from its file is a page document (`LocalPageView`): its link-catching script and its navigation
    /// policy handed the download on as a link, and the `blob:` address went to the system, which asked what was to open it.
    @Test(.timeLimit(.minutes(2 * SanitizerScale.factor)))
    func `from a page document is saved, not handed over as a link`() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "blob-document-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let saved = folder.appending(path: "Downloads")
        let previous = DownloadCenter.shared.settings
        DownloadCenter.shared.settings.folder = saved
        DownloadCenter.shared.settings.askWhereToSave = false
        defer { DownloadCenter.shared.settings = previous }
        let file = folder.appending(path: "index.html")
        try Self.page.write(to: file, atomically: true, encoding: .utf8)
        var followed: [URL] = []
        let loader = LocalPageLoader { followed.append($0) }
        let configuration = WKWebViewConfiguration()
        LocalPageLinks.install(in: configuration.userContentController) { [weak loader] in loader?.onLink($0) }
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 400, height: 300), configuration: configuration)
        TestProcessPools.keep(view)
        view.navigationDelegate = loader
        loader.view = view
        let before = Set(DownloadCenter.shared.items.map(ObjectIdentifier.init))
        loader.show(.init(text: Self.page, file: file, allowsNetwork: false))
        var found: DownloadItem?
        try await waitUntil(timeout: .seconds(90), every: .milliseconds(50), label: "the download ends") {
            found = DownloadCenter.shared.items.first { !before.contains(ObjectIdentifier($0)) && $0.state != .running }
            return found != nil || !followed.isEmpty
        }
        #expect(followed.isEmpty, "handed over as a link: \(followed)")
        let item = try #require(found)
        #expect(item.state == .finished)
        let bytes = try Data(contentsOf: try #require(item.destination))
        #expect(bytes.starts(with: [0x89, 0x50, 0x4E, 0x47]))
    }
}
