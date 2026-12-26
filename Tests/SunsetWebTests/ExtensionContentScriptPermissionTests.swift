import AemiTestKit
import Foundation
import SunsetTestSupport
import Testing
import WebKit

@testable import SunsetWeb
@testable import SunsetWebModel

/// Regression tests for MV3 password managers (such as SafeInCloud) whose `host_permissions` only name
/// `http://localhost/` while their `content_scripts` match `http://*/*` / `https://*/*`, whose background worker
/// talks to `http://localhost:<port>`, and whose extension pages use `chrome.notifications` / `chrome.offscreen`.
@MainActor
@Suite(
    "MV3 content-script permissions, localhost fetch, and Chrome MV3 shims",
    .serialized,
    .timeLimit(.minutes(1 * SanitizerScale.factor))
)
struct ExtensionContentScriptPermissionTests {
    @Test func `content-script-only match patterns inject and service worker can fetch localhost port`() async throws {
        let root = URL(filePath: NSTemporaryDirectory()).appending(path: "exthost-sic-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appending(path: "src")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let manifest = #"""
            {"manifest_version": 3, "name": "SafeLike", "version": "1.0", "description": "Password manager probe.",
             "permissions": ["storage", "notifications", "offscreen"],
             "host_permissions": ["http://localhost/"],
             "background": {"service_worker": "w.js"},
             "content_scripts": [{"matches": ["http://*/*", "https://*/*"], "js": ["c.js"], "run_at": "document_end"}]}
            """#
        try Data(manifest.utf8).write(to: folder.appending(path: "manifest.json"))
        let server = try EchoServer()
        try Data(
            """
            chrome.runtime.onMessage.addListener((m, s, reply) => {
              fetch("http://localhost:\(server.port)/ping")
                .then(r => reply({ from: "safe-worker", status: r.status }))
                .catch(e => reply({ from: "safe-worker", error: String(e) }));
              return true;
            });
            """
            .utf8
        )
        .write(to: folder.appending(path: "w.js"))
        try Data(ExtensionHostTests.content.utf8).write(to: folder.appending(path: "c.js"))

        // Read must report both host_permissions and content_scripts match patterns.
        let candidate = try await ExtensionHost.read(folder)
        #expect(candidate.sites.contains("http://*/*"))
        #expect(candidate.sites.contains("https://*/*"))
        #expect(candidate.sites.contains("http://localhost/"))

        // Existing pre-fix installs only persisted `http://localhost/` in `granted`, yet content scripts must still run.
        let profile = UUID()
        var store = ExtensionStore(root: root.appending(path: "Extensions"), profile: profile)
        try store.install(
            from: folder,
            name: "SafeLike",
            granted: ["storage", "notifications", "offscreen", "http://localhost/"]
        )
        ExtensionHosts.shared.root = root.appending(path: "Extensions")
        defer { ExtensionHosts.shared.reset() }
        let host = try #require(ExtensionHosts.shared.host(for: profile))
        await host.ready()
        let helper = ExtensionHostTests()
        await helper.backgroundLoaded(of: host)

        let found = try await helper.dataset(of: "/login", private: false, profile: profile, port: server.port)
        #expect(found["ext"] as? String == "ran")
        let workerAnswer = try #require(found["worker"] as? String)
        #expect(workerAnswer.contains(#""from":"safe-worker""#), "\(workerAnswer)")
        #expect(workerAnswer.contains(#""status":200"#), "localhost fetch failed: \(workerAnswer)")
    }

    @Test func `extension HTML pages receive Chrome MV3 notifications and offscreen shims`() async throws {
        let root = URL(filePath: NSTemporaryDirectory()).appending(path: "exthost-shim-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appending(path: "src")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let manifest = #"""
            {"manifest_version": 2, "name": "ShimProbe", "version": "1.0", "description": "Shim test.",
             "permissions": ["http://127.0.0.1/*"], "background": {"page": "b.html"},
             "content_scripts": [{"matches": ["http://127.0.0.1/*"], "js": ["c.js"], "run_at": "document_end"}]}
            """#
        try Data(manifest.utf8).write(to: folder.appending(path: "manifest.json"))
        try Data(#"<!doctype html><script src="b.js"></script>"#.utf8).write(to: folder.appending(path: "b.html"))
        try Data(
            """
            chrome.runtime.onMessage.addListener(() => Promise.resolve({
              hasNotif: typeof chrome.notifications?.create === "function",
              hasOffscreen: typeof chrome.offscreen?.createDocument === "function"
            }));
            """
            .utf8
        )
        .write(to: folder.appending(path: "b.js"))
        try Data(ExtensionHostTests.content.utf8).write(to: folder.appending(path: "c.js"))

        let profile = UUID()
        ExtensionHosts.shared.root = root.appending(path: "Extensions")
        defer { ExtensionHosts.shared.reset() }
        let host = try #require(ExtensionHosts.shared.host(for: profile))
        await host.ready()
        try await host.install(ExtensionHost.read(folder))
        let server = try EchoServer()
        let helper = ExtensionHostTests()
        let found = try await helper.dataset(of: "/shim", private: false, profile: profile, port: server.port)
        let answer = try #require(found["worker"] as? String)
        #expect(answer.contains(#""hasNotif":true"#), "\(answer)")
        #expect(answer.contains(#""hasOffscreen":true"#), "\(answer)")
    }
}
