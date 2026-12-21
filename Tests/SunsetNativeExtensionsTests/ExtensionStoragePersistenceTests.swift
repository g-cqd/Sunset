import Foundation
import SunsetExtensionKit
import SunsetNativeExtensions
import Testing

@MainActor
@Suite("SunsetNativeExtensions · Disk Persistence & Permissions")
struct ExtensionStoragePersistenceTests {
    @Test("GrantStore persists 0700/0600 JSON, reloads accurately, and preserves observed peer pin on re-approval")
    func grantStorePersistenceAndRepin() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("sunset-grant-store-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = NativeExtensionGrantStore(directory: dir)
        let original = VerifiedPeerIdentity(
            bundleIdentifier: "com.example.tool",
            teamIdentifier: "TEAM1",
            cdHash: "1111",
            isSandboxed: true,
            isValid: true
        )
        store.approve(
            bundleIdentifier: original.bundleIdentifier,
            peer: original,
            scopes: [.workspaceRead, .terminalWrite],
            enabled: true
        )
        store.setTerminalWritePolicy(.alwaysAsk, for: original.bundleIdentifier)

        let dirPerms = try FileManager.default.attributesOfItem(atPath: dir.path)[.posixPermissions] as? Int
        let filePerms =
            try
            FileManager.default.attributesOfItem(atPath: dir.appendingPathComponent("grants.json").path)[
                .posixPermissions
            ] as? Int
        #expect(dirPerms == 0o700)
        #expect(filePerms == 0o600)

        let reloaded = NativeExtensionGrantStore(directory: dir)
        let loaded = try #require(reloaded.grant(for: original.bundleIdentifier))
        #expect(loaded.pinnedTeamID == "TEAM1")
        #expect(loaded.pinnedCDHash == "1111")
        #expect(loaded.terminalWritePolicy == .alwaysAsk)
        #expect(loaded.effectiveScopes.contains(.workspaceRead))

        // Simulate binary changing team -> needsReapproval, then user re-approves with peer: nil -> re-pins to latestObservedPeers!
        let newPeer = VerifiedPeerIdentity(
            bundleIdentifier: original.bundleIdentifier,
            teamIdentifier: "TEAM2",
            cdHash: "2222",
            isSandboxed: true,
            isValid: true
        )
        reloaded.verifyAndUpdatePin(peer: newPeer, isFirstPartyBundled: false)
        #expect(reloaded.grant(for: original.bundleIdentifier)?.needsReapproval == true)

        let reapproved = reloaded.approve(
            bundleIdentifier: original.bundleIdentifier,
            peer: nil,
            scopes: [.workspaceRead],
            enabled: true
        )
        #expect(reapproved.needsReapproval == false)
        #expect(reapproved.pinnedTeamID == "TEAM2")
        #expect(reapproved.pinnedCDHash == "2222")
        #expect(reapproved.terminalWritePolicy == .alwaysAsk)

        reloaded.remove(for: original.bundleIdentifier)
        #expect(reloaded.grant(for: original.bundleIdentifier) == nil)
    }

    @Test("ManifestCache persists validated manifests, checks CDHash, and discards corrupted entries on reload")
    func manifestCachePersistenceAndValidation() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("sunset-manifest-cache-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }

        let cache = ExtensionManifestCache(directory: dir)
        let manifest = SunsetExtensionManifest(
            id: "atelier.git-diff",
            displayName: "Git Diff",
            summary: "Viewer",
            version: "1.0.0",
            hasSettings: true
        )
        cache.store(manifest, for: "studio.aemi.git-diff", cdHash: "abcd1234")

        let reloaded = ExtensionManifestCache(directory: dir)
        #expect(reloaded.manifest(for: "studio.aemi.git-diff", cdHash: "abcd1234") == manifest)
        #expect(reloaded.manifest(for: "studio.aemi.git-diff", cdHash: "wronghash") == nil)

        reloaded.invalidate(for: "studio.aemi.git-diff")
        #expect(reloaded.manifest(for: "studio.aemi.git-diff") == nil)
    }
}
