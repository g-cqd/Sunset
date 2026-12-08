import AemiTestKit
import Foundation
import SunsetPane
import SunsetShellModel
import SunsetTestSupport
import Testing
import WebKit

@testable import SunsetWeb
@testable import SunsetWebModel

/// A probe, run by hand: a real extension's popup, opened on a page's tab as the app opens it, draws text.
/// `SUNSET_PROBE_EXTENSION` names a package (a `.xpi`, `.crx`, `.zip` or a folder); without it the test does nothing.
extension ExtensionHostTests {
    @Test(.timeLimit(.minutes(3)))
    func `probe: a real extension's popup draws its page`() async throws {
        guard let path = ProcessInfo.processInfo.environment["SUNSET_PROBE_EXTENSION"] else { return }
        let root = URL(filePath: NSTemporaryDirectory()).appending(path: "extprobe-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        defer { ExtensionHosts.shared.reset() }
        ExtensionHosts.shared.root = root.appending(path: "Extensions")
        let host = try #require(ExtensionHosts.shared.host(for: UUID()))
        await host.ready()
        try await host.install(try await ExtensionHost.read(URL(filePath: path)))
        let server = try EchoServer(pages: ["/page": "<p>a page</p>"])
        var settings = WebSettings(applicationName: "Version/26.0 Safari/605.1.15")
        settings.profile = host.profile
        let tabs = TabsModel()
        tabs.makeContent = { _ in
            WebContent(url: URL(string: "http://127.0.0.1:\(server.port)/page"), settings: settings)
        }
        tabs.newTab()
        let window = ExtensionWindow(
            profile: host.profile,
            isPrivate: false,
            pages: { [weak tabs] in tabs?.everyContent.compactMap { $0 as? WebContent } ?? [] },
            shown: { [weak tabs] in tabs?.selectedContent as? WebContent }
        )
        ExtensionHosts.shared.windows = { [window] }
        ExtensionHosts.shared.focused = { window }
        ExtensionHosts.shared.sync()
        let page = try #require(tabs.selectedContent as? WebContent)
        page.setState(focused: true, visible: true)
        defer { page.stop() }
        try await waitUntil(timeout: .seconds(20), label: "the page loads") { page.webView?.isLoading == false }
        let tab = try #require(page.extensionTab)
        let action = try #require(host.actions(for: tab).first)
        var popup: WKWebView?
        host.presentPopup = { _, shown in popup = shown.popupWebView }
        host.perform(action.id, for: tab)
        try await waitUntil(timeout: .seconds(20), label: "the popup asked for") { popup != nil }
        let view = try #require(popup)
        var text = ""
        // A first install loads its data before it answers: up to a minute.
        for _ in 0 ..< 600 where text.isEmpty {
            await RealWait.pass(.milliseconds(100))
            text =
                (try? await view.evaluateJavaScript("(document.body && document.body.innerText || '').trim()"))
                as? String ?? ""
        }
        print("PROBE popup text: \(text.prefix(300).replacingOccurrences(of: "\n", with: " | "))")
        #expect(!text.isEmpty, "the popup drew nothing")
    }
}
