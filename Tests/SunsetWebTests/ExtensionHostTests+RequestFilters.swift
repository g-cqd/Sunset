import AemiTestKit
import Foundation
import SunsetTestSupport
import Testing
import WebKit

@testable import SunsetWeb

/// In `ExtensionHostTests`' suite. A Firefox or Chrome extension's background registers `webRequest` listeners as Privacy
/// Badger does: with `ws://` and `wss://` patterns, which WebKit refused (the background stopped there), and with
/// `OnBeforeRequestOptions`, which WebKit has not. Its popup, asking the background, drew nothing (2026-12-07).
extension ExtensionHostTests {
    @Test func `a background that filters WebSocket requests starts, and its popup gets its answer`() async throws {
        let root = URL(filePath: NSTemporaryDirectory()).appending(path: "extfilters-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        defer { ExtensionHosts.shared.reset() }
        let folder = root.appending(path: "src")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let files = [
            "manifest.json": #"""
            {"manifest_version": 2, "name": "Filters", "version": "1.0", "description": "A test.",
             "background": {"page": "bg.html"}, "browser_action": {"default_title": "Ask", "default_popup": "p.html"},
             "permissions": ["webRequest", "webRequestBlocking", "<all_urls>"]}
            """#,
            "bg.html": #"<script src="bg.js"></script>"#,
            "bg.js": """
            chrome.webRequest.onBeforeRequest.addListener(() => {},
              { urls: ["http://*/*", "https://*/*", "ws://*/*", "wss://*/*"] },
              [chrome.webRequest.OnBeforeRequestOptions.BLOCKING]);
            chrome.runtime.onMessage.addListener((message, sender, reply) => { if (message === "ready?") reply("ready"); });
            """,
            "p.html": #"<body><script src="p.js"></script></body>"#,
            "p.js":
                #"chrome.runtime.sendMessage("ready?", (answer) => { document.body.dataset.seen = String(answer); });"#
        ]
        for (name, text) in files { try Data(text.utf8).write(to: folder.appending(path: name)) }
        ExtensionHosts.shared.root = root.appending(path: "Extensions")
        let host = try #require(ExtensionHosts.shared.host(for: UUID()))
        await host.ready()
        try await host.install(ExtensionHost.read(folder))
        let action = try #require(host.actions(for: nil).first)
        var popup: WKWebView?
        host.presentPopup = { _, shown in popup = shown.popupWebView }
        host.perform(action.id, for: nil)
        try await waitUntil(timeout: .seconds(10), label: "the popup asked for") { popup != nil }
        let view = try #require(popup)
        var seen = "none"
        for _ in 0 ..< 100 * SanitizerScale.factor where seen == "none" {
            await RealWait.pass(.milliseconds(100))
            seen = (try? await view.evaluateJavaScript("document.body.dataset.seen ?? 'none'")) as? String ?? "none"
        }
        #expect(seen == "ready", "the background answered: \(seen)")
    }
}
