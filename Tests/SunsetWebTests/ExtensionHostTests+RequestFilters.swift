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

    /// A Chrome extension's background, as Privacy Badger's: it sets its badge's text colour, then adds its rules in one update
    /// and waits for the call back, one rule's regex beyond WebKit's engine. WebKit had no `setBadgeTextColor`, and refused the
    /// whole update by throwing: its start never ended (2026-12-07). The other rules are added, and the call back comes.
    @Test func `a background that adds rules one of which WebKit refuses gets the rest added, and its answer`()
        async throws
    {
        let root = URL(filePath: NSTemporaryDirectory()).appending(path: "extrules-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        defer { ExtensionHosts.shared.reset() }
        let folder = root.appending(path: "src")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let files = [
            "manifest.json": #"""
            {"manifest_version": 2, "name": "Rules", "version": "1.0", "description": "A test.",
             "background": {"scripts": ["bg.js"]}, "browser_action": {"default_title": "Ask", "default_popup": "p.html"},
             "permissions": ["declarativeNetRequest"]}
            """#,
            "bg.js": #"""
            let answer = "none";
            chrome.runtime.onMessage.addListener((message, sender, reply) => { if (message === "rules?") reply(answer); });
            try {
              (chrome.action || chrome.browserAction).setBadgeTextColor({ color: "#fff" });
              chrome.declarativeNetRequest.updateDynamicRules({ removeRuleIds: [1, 2, 3], addRules: [
                { id: 1, priority: 1, action: { type: "block" }, condition: { urlFilter: "one.example.org" } },
                { id: 2, priority: 1, action: { type: "block" }, condition: { regexFilter: "^https?://(?=x)y" } },
                { id: 3, priority: 1, action: { type: "block" }, condition: { urlFilter: "three.example.org" } }
              ] }, () => {
                chrome.declarativeNetRequest.getDynamicRules().then((rules) => {
                  answer = rules.map((rule) => rule.id).sort().join(",");
                });
              });
            } catch (error) {
              answer = "threw " + error;
            }
            """#,
            "p.html": #"<body><script src="p.js"></script></body>"#,
            "p.js": #"""
            const ask = () => chrome.runtime.sendMessage("rules?", (answer) => {
              if (answer === "none") setTimeout(ask, 100); else document.body.dataset.seen = String(answer);
            });
            ask();
            """#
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
        #expect(seen == "1,3", "the rules WebKit took: \(seen)")
    }
}
