import Foundation
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetRuntime
import Testing

@MainActor
@Suite("SunsetNativeExtensions · Storage, Alert, Read & Bookmark Guardrails")
struct ExtensionBrokerGuardrailTests {
    private let manifest = SunsetExtensionManifest(
        id: "atelier.git-diff",
        displayName: "Git Diff",
        summary: "Diff viewer",
        version: "1.0.0",
        requestedScopes: [
            .uiPane, .uiDialogs, .storageOwn, .documentsRead, .webTabsRead, .terminalRead, .terminalSpawn,
            .terminalWrite, .filesWorkspace
        ]
    )

    @Test(
        "Broker sanitizes storage paths, clamps alerts & terminal reads, filters docs/web tabs, and rejects unauthorized bookmarks"
    )
    func storageAlertReadAndBookmarkGuardrails() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("sunset-ext-guard-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = NativeExtensionGrantStore()
        let host = MockBrokerHost(root: root)
        let broker = ExtensionBroker(grantStore: store, delegate: host)
        let trickyID = "../../evil/ext"
        store.approve(
            bundleIdentifier: trickyID,
            peer: nil,
            scopes: [.documentsRead, .webTabsRead, .terminalRead, .filesWorkspace],
            enabled: true,
            inPrivateWindows: false
        )

        let storageReply = await broker.handle(.storageDirectory, from: trickyID, manifest: manifest)
        guard case .storagePath(let path) = storageReply else {
            Issue.record("expected storagePath")
            return
        }
        #expect(path.hasPrefix(root.path + "/"))
        #expect(!path.contains(".."))
        let perms = try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int
        #expect(perms == 0o700)

        _ = await broker.handle(
            .presentAlert(title: "T", message: "M", buttons: ["1", "2", "3", "4", "5", "6"], destructiveIndex: 10),
            from: trickyID,
            manifest: manifest
        )
        #expect(host.lastAlertButtons == ["1", "2", "3", "4"])

        _ = await broker.handle(.readTerminal(paneID: nil, maxLines: 500_000), from: trickyID, manifest: manifest)
        #expect(host.lastReadTerminalMaxLines == 20_000)
        #expect(host.lastReadTerminalRedact == true)

        if case .panes(let docs) = await broker.handle(.listDocuments, from: trickyID, manifest: manifest) {
            #expect(docs.map(\.paneID) == ["doc-pub"])
        } else {
            Issue.record("expected docs")
        }
        if case .panes(let tabs) = await broker.handle(.listWebTabs, from: trickyID, manifest: manifest) {
            #expect(tabs.map(\.paneID) == ["pub-1"])
        } else {
            Issue.record("expected web tabs")
        }

        host.bookmarkResult = nil
        let deniedBM = await broker.handle(
            .requestWorkspaceBookmark(path: "/Users/gc/.ssh", readWrite: false),
            from: trickyID,
            manifest: manifest
        )
        if case .denied(.filesWorkspace, _) = deniedBM {} else { Issue.record("expected filesWorkspace denial") }
    }

    @Test("Broker clamps oversized metadata and enforces confirmation + revocation on spawnTerminal commands")
    func metadataClampingAndSpawnTerminalConfirmation() async {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("sunset-ext-meta-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = NativeExtensionGrantStore()
        let host = MockBrokerHost(root: root)
        let broker = ExtensionBroker(grantStore: store, delegate: host)
        let bundleID = "studio.aemi.atelier.git-diff"
        store.approve(bundleIdentifier: bundleID, peer: nil, scopes: [.terminalSpawn, .terminalWrite], enabled: true)

        let huge = SunsetPaneMetadata(
            title: String(repeating: "A", count: 500),
            detail: String(repeating: "B", count: 500),
            progress: 9.0,
            searchTerms: Array(repeating: String(repeating: "z", count: 200), count: 50),
            activeDirectory: "../escape"
        )
        #expect(
            await broker.handle(.updateMetadata(sessionID: UUID(), metadata: huge), from: bundleID, manifest: manifest)
                == .ok
        )
        #expect(host.lastMetadata?.title.count == SunsetExtensionManifest.maxTitleLength)
        #expect(host.lastMetadata?.progress == 1.0)
        #expect(host.lastMetadata?.searchTerms.count == 32)
        #expect(host.lastMetadata?.activeDirectory == nil)

        host.alertAnswer = 0
        let denied = await broker.handle(
            .spawnTerminal(directory: "/tmp", command: "id"),
            from: bundleID,
            manifest: manifest
        )
        if case .denied(.terminalSpawn, _) = denied {} else { Issue.record("expected spawnTerminal refusal") }

        host.alertAnswer = 1
        let allowed = await broker.handle(
            .spawnTerminal(directory: "/tmp", command: "id"),
            from: bundleID,
            manifest: manifest
        )
        if case .paneOpened = allowed {} else { Issue.record("expected spawnTerminal allowed") }

        broker.revokeSessionApprovals(for: bundleID)
        host.alertAnswer = 0
        let rePrompted = await broker.handle(
            .writeTerminal(paneID: nil, text: "echo hi\n"),
            from: bundleID,
            manifest: manifest
        )
        if case .denied(.terminalWrite, _) = rePrompted {} else { Issue.record("expected re-prompt after revocation") }
    }

    @Test("Broker isolates per-extension picked file bookmarks and blocks concurrent terminal-write dialogs")
    func perBundleBookmarksAndConcurrentTerminalWriteDialogGuard() async {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("sunset-ext-iso-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = NativeExtensionGrantStore()
        let host = MockBrokerHost(root: root)
        let broker = ExtensionBroker(grantStore: store, delegate: host)

        let extA = "com.example.ext-a"
        let extB = "com.example.ext-b"
        store.approve(bundleIdentifier: extA, peer: nil, scopes: [.filesWorkspace], enabled: true)
        store.approve(bundleIdentifier: extB, peer: nil, scopes: [.filesWorkspace], enabled: true)
        _ = await broker.handle(
            .openFilePanel(title: "Pick", canChooseFiles: true, canChooseDirectories: true, allowsMultiple: false),
            from: extA,
            manifest: manifest
        )
        let pickedPath = "/private/tmp/picked-\(extA)"
        host.pickedPathsByBundle[extA] = [pickedPath]
        if case .bookmark = await broker.handle(
            .requestWorkspaceBookmark(path: pickedPath, readWrite: false),
            from: extA,
            manifest: manifest
        ) {
        } else {
            Issue.record("expected Extension A to receive bookmark for its own picked path")
        }
        if case .denied(.filesWorkspace, _) = await broker.handle(
            .requestWorkspaceBookmark(path: pickedPath, readWrite: false),
            from: extB,
            manifest: manifest
        ) {
        } else {
            Issue.record("expected Extension B denied bookmark for path picked only by Extension A")
        }

        store.approve(bundleIdentifier: extA, peer: nil, scopes: [.terminalWrite], enabled: true)
        store.setTerminalWritePolicy(.alwaysAsk, for: extA)
        host.suspendAlerts = true
        let runtime = Runtime.live
        let firstTask = runtime.task {
            await broker.handle(.writeTerminal(paneID: nil, text: "echo 1\n"), from: extA, manifest: manifest)
        }
        await runtime.yieldTurn()
        let secondReply = await broker.handle(
            .writeTerminal(paneID: nil, text: "echo 2\n"),
            from: extA,
            manifest: manifest
        )
        if case .denied(.terminalWrite, _) = secondReply {
        } else {
            Issue.record("expected concurrent terminal.write denied while dialog is active")
        }
        host.alertContinuation?.resume(returning: 1)
        host.suspendAlerts = false
        #expect(await firstTask.value == .ok)
    }
}
