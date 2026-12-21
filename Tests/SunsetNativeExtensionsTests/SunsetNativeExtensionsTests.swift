import Foundation
import SunsetExtensionKit
import SunsetNativeExtensions
import Testing

@MainActor
@Suite("SunsetNativeExtensions · Broker Guardrails")
struct SunsetNativeExtensionsTests {
    private let bundleID = "studio.aemi.atelier.git-diff"
    private let manifest = SunsetExtensionManifest(
        id: "atelier.git-diff",
        displayName: "Git Diff",
        summary: "Diff viewer",
        version: "1.0.0",
        requestedScopes: [
            .uiPane, .uiSettings, .uiTheme, .uiDialogs, .storageOwn,
            .workspaceRead, .workspaceManage, .terminalCwdRead, .notificationsPost,
            .terminalWrite, .webNavigate, .privateWindows
        ]
    )

    private struct Harness {
        let store: NativeExtensionGrantStore
        let host: MockBrokerHost
        let broker: ExtensionBroker
        let root: URL
    }

    private func makeBroker() -> Harness {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("sunset-ext-broker-\(UUID().uuidString)")
        let store = NativeExtensionGrantStore()
        let host = MockBrokerHost(root: root)
        return Harness(store: store, host: host, broker: ExtensionBroker(grantStore: store, delegate: host), root: root)
    }

    @Test("Broker enforces manifest ceiling, grants, MDM policy, and private window filtering")
    func scopeAndPrivacyEnforcement() async {
        let h = makeBroker()
        defer { try? FileManager.default.removeItem(at: h.root) }

        let denied = await h.broker.handle(.activeTerminalDirectory, from: bundleID, manifest: manifest)
        if case .denied(let scope, _) = denied {
            #expect(scope == .terminalCwdRead)
        } else {
            Issue.record("expected denied")
        }

        h.store.approve(
            bundleIdentifier: bundleID,
            peer: nil,
            scopes: [.workspaceRead, .terminalCwdRead],
            enabled: true,
            inPrivateWindows: false
        )
        let panesReply = await h.broker.handle(.listPanes(includePrivate: true), from: bundleID, manifest: manifest)
        if case .panes(let panes) = panesReply {
            #expect(panes.map(\.paneID) == ["pub-1"])
        } else {
            Issue.record("expected panes")
        }

        h.store.setScope(.clipboardRead, granted: true, for: bundleID)
        let undeclared = await h.broker.handle(.readClipboard, from: bundleID, manifest: manifest)
        if case .denied(let scope, _) = undeclared {
            #expect(scope == .clipboardRead)
        } else {
            Issue.record("expected denied")
        }

        h.host.forbidsExtensionsByPolicy = true
        let mdm = await h.broker.handle(.activeTerminalDirectory, from: bundleID, manifest: manifest)
        if case .denied = mdm {} else { Issue.record("expected MDM denial") }
    }

    @Test("Broker enforces URL allowlist, path canonicalization, rate limiting, and terminal write confirmation")
    func guardrailsAndTerminalWrite() async {
        let h = makeBroker()
        defer { try? FileManager.default.removeItem(at: h.root) }
        h.store.approve(
            bundleIdentifier: bundleID,
            peer: nil,
            scopes: [.workspaceManage, .notificationsPost, .webNavigate, .terminalWrite],
            enabled: true
        )

        let bad = await h.broker.handle(
            .navigateWeb(paneID: nil, url: "file:///etc/passwd", newTab: true),
            from: bundleID,
            manifest: manifest
        )
        if case .denied(.webNavigate, _) = bad {} else { Issue.record("expected file:// denied") }
        let okURL = await h.broker.handle(
            .navigateWeb(paneID: nil, url: "https://github.com/g-cqd/Sunset", newTab: true),
            from: bundleID,
            manifest: manifest
        )
        #expect(okURL == .ok && h.host.navigatedURLs.count == 1)

        let rel = await h.broker.handle(
            .openFile(path: "../../etc/passwd", line: nil, split: true),
            from: bundleID,
            manifest: manifest
        )
        if case .error = rel {} else { Issue.record("expected relative path error") }

        let t0 = Date(timeIntervalSince1970: 1000)
        #expect(
            await h.broker.handle(.postNotification(title: "A", body: "1"), from: bundleID, manifest: manifest, now: t0)
                == .ok
        )
        let lim = await h.broker.handle(
            .postNotification(title: "B", body: "2"),
            from: bundleID,
            manifest: manifest,
            now: t0.addingTimeInterval(0.2)
        )
        if case .error = lim {} else { Issue.record("expected rate-limit error") }

        h.host.alertAnswer = 0
        let ref = await h.broker.handle(
            .writeTerminal(paneID: nil, text: "rm -rf /"),
            from: bundleID,
            manifest: manifest
        )
        if case .denied(.terminalWrite, _) = ref {} else { Issue.record("expected terminalWrite refusal") }
        #expect(h.host.lastAlertExtension == "Git Diff")

        h.host.alertAnswer = 1
        #expect(
            await h.broker.handle(.writeTerminal(paneID: nil, text: "git status\n"), from: bundleID, manifest: manifest)
                == .ok
        )
        #expect(h.host.terminalWritten == ["git status\n"])
    }
}
