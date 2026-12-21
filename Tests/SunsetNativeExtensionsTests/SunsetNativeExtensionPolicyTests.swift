import Foundation
import SunsetExtensionKit
import SunsetNativeExtensions
import Testing

@MainActor
@Suite("SunsetNativeExtensions · Grant Pinning & Circuit Breaker")
struct SunsetNativeExtensionPolicyTests {
    @Test("Grant store revokes non-baseline scopes on Team ID mismatch, ad-hoc CDHash change, and sandbox downgrade")
    func grantPinningAndTamperRevocation() {
        let store = NativeExtensionGrantStore()
        let peer = VerifiedPeerIdentity(
            bundleIdentifier: "com.thirdparty.ext",
            teamIdentifier: "TEAM111111",
            cdHash: "aaaa",
            isSandboxed: true,
            isValid: true
        )
        store.approve(
            bundleIdentifier: peer.bundleIdentifier,
            peer: peer,
            scopes: [.workspaceRead, .terminalCwdRead],
            enabled: true
        )
        #expect(store.grant(for: peer.bundleIdentifier)?.effectiveScopes.contains(.workspaceRead) == true)

        let swappedTeam = VerifiedPeerIdentity(
            bundleIdentifier: peer.bundleIdentifier,
            teamIdentifier: "TEAM999999",
            cdHash: "bbbb",
            isSandboxed: true,
            isValid: true
        )
        let afterSwap = store.verifyAndUpdatePin(peer: swappedTeam, isFirstPartyBundled: false)
        #expect(afterSwap?.needsReapproval == true)
        #expect(afterSwap?.effectiveScopes.contains(.workspaceRead) == false)

        store.approve(bundleIdentifier: peer.bundleIdentifier, peer: peer, scopes: [.workspaceRead], enabled: true)
        let unsandboxed = VerifiedPeerIdentity(
            bundleIdentifier: peer.bundleIdentifier,
            teamIdentifier: "TEAM111111",
            cdHash: "cccc",
            isSandboxed: false,
            isValid: true
        )
        let afterDowngrade = store.verifyAndUpdatePin(peer: unsandboxed, isFirstPartyBundled: false)
        #expect(afterDowngrade?.needsReapproval == true)
        #expect(afterDowngrade?.reapprovalReason == "Extension dropped App Sandbox")

        let adhoc = VerifiedPeerIdentity(
            bundleIdentifier: "dev.adhoc.ext",
            teamIdentifier: nil,
            cdHash: "1111",
            isSandboxed: false,
            isValid: true
        )
        store.approve(bundleIdentifier: adhoc.bundleIdentifier, peer: adhoc, scopes: [.workspaceRead], enabled: true)
        let mutatedAdhoc = VerifiedPeerIdentity(
            bundleIdentifier: "dev.adhoc.ext",
            teamIdentifier: nil,
            cdHash: "2222",
            isSandboxed: false,
            isValid: true
        )
        let afterMut = store.verifyAndUpdatePin(peer: mutatedAdhoc, isFirstPartyBundled: false)
        #expect(afterMut?.needsReapproval == true)
    }

    @Test("Offline-approved grants TOFU-pin on first valid connection and revoke on subsequent tamper")
    func offlineGrantTOFUPinning() {
        let store = NativeExtensionGrantStore()
        let offlineID = "com.offline.ext"
        store.approve(bundleIdentifier: offlineID, peer: nil, scopes: [.workspaceRead], enabled: true)
        let firstSeen = VerifiedPeerIdentity(
            bundleIdentifier: offlineID,
            teamIdentifier: nil,
            cdHash: "deadbeef",
            isSandboxed: true,
            isValid: true
        )
        let pinned = store.verifyAndUpdatePin(peer: firstSeen, isFirstPartyBundled: false)
        #expect(pinned?.pinnedCDHash == "deadbeef")
        #expect(pinned?.wasSandboxed == true)
        #expect(pinned?.needsReapproval == false)

        let tamperedAfterTOFU = VerifiedPeerIdentity(
            bundleIdentifier: offlineID,
            teamIdentifier: nil,
            cdHash: "cafebabe",
            isSandboxed: true,
            isValid: true
        )
        let revokedAfterTOFU = store.verifyAndUpdatePin(peer: tamperedAfterTOFU, isFirstPartyBundled: false)
        #expect(revokedAfterTOFU?.needsReapproval == true)
    }

    @Test("3-strikes circuit breaker trips after 3 crashes within 30s and resets cleanly")
    func circuitBreaker() {
        var breaker = ExtensionCircuitBreaker(maxCrashes: 3, windowSeconds: 30)
        let t0 = Date(timeIntervalSince1970: 5000)
        let first = breaker.recordCrash(for: "ext.a", at: t0)
        let second = breaker.recordCrash(for: "ext.a", at: t0.addingTimeInterval(5))
        let third = breaker.recordCrash(for: "ext.a", at: t0.addingTimeInterval(10))
        #expect(!first)
        #expect(!second)
        #expect(third)
        #expect(breaker.isTripped(for: "ext.a"))

        breaker.reset(for: "ext.a")
        #expect(!breaker.isTripped(for: "ext.a"))
    }
}
