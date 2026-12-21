public import Foundation
public import SunsetExtensionKit

/// Persists native extension grants and enforces Team ID / CDHash / sandbox-downgrade pinning.
@MainActor
public final class NativeExtensionGrantStore {
    private let fileURL: URL?
    private(set) public var grants: [String: NativeExtensionGrant] = [:]
    /// Most recently observed peer identity per bundle ID, preserved so user re-approval re-pins accurately.
    private var latestObservedPeers: [String: VerifiedPeerIdentity] = [:]

    public init(directory: URL? = nil) {
        self.fileURL = directory?.appendingPathComponent("grants.json")
        self.grants = PrivateJSONStore.load([String: NativeExtensionGrant].self, from: fileURL) ?? [:]
    }

    public func grant(for bundleID: String) -> NativeExtensionGrant? {
        grants[bundleID]
    }

    /// Verifies `peer` against the pinned grant record, revoking non-baseline scopes on tamper or sandbox drop.
    @discardableResult
    public func verifyAndUpdatePin(
        peer: VerifiedPeerIdentity,
        isFirstPartyBundled: Bool
    ) -> NativeExtensionGrant? {
        latestObservedPeers[peer.bundleIdentifier] = peer
        guard var record = grants[peer.bundleIdentifier] else { return nil }
        if !peer.isValid {
            revoke(&record, reason: "Code signature invalid")
        } else if !isFirstPartyBundled {
            if record.pinnedTeamID == nil && record.pinnedCDHash.isEmpty {
                // First verified connection for an offline-approved grant: pin its live signing identity (TOFU).
                record.pinnedTeamID = peer.teamIdentifier
                record.pinnedCDHash = peer.cdHash
                record.wasSandboxed = peer.isSandboxed
            } else {
                if let pinnedTeam = record.pinnedTeamID, peer.teamIdentifier != pinnedTeam {
                    revoke(&record, reason: "Signing team changed")
                } else if record.pinnedTeamID == nil, !record.pinnedCDHash.isEmpty, peer.cdHash != record.pinnedCDHash {
                    revoke(&record, reason: "Unsigned or ad-hoc binary changed on disk")
                }
                if record.wasSandboxed && !peer.isSandboxed {
                    revoke(&record, reason: "Extension dropped App Sandbox")
                }
            }
        }
        grants[peer.bundleIdentifier] = record
        PrivateJSONStore.save(grants, to: fileURL)
        return record
    }

    @discardableResult
    public func approve(
        bundleIdentifier: String,
        peer: VerifiedPeerIdentity?,
        scopes: Set<SunsetExtensionScope>,
        enabled: Bool = true,
        inPrivateWindows: Bool = false
    ) -> NativeExtensionGrant {
        let effectivePeer = peer ?? latestObservedPeers[bundleIdentifier]
        let existing = grants[bundleIdentifier]
        let record = NativeExtensionGrant(
            bundleIdentifier: bundleIdentifier,
            pinnedTeamID: effectivePeer?.teamIdentifier ?? existing?.pinnedTeamID,
            pinnedCDHash: effectivePeer?.cdHash ?? existing?.pinnedCDHash ?? "",
            wasSandboxed: effectivePeer?.isSandboxed ?? existing?.wasSandboxed ?? false,
            enabled: enabled,
            grantedScopes: scopes.union(SunsetExtensionScope.baselineSet),
            inPrivateWindows: inPrivateWindows,
            terminalWritePolicy: existing?.terminalWritePolicy ?? .oncePerSession,
            needsReapproval: false,
            reapprovalReason: nil
        )
        grants[bundleIdentifier] = record
        PrivateJSONStore.save(grants, to: fileURL)
        return record
    }

    public func setEnabled(_ enabled: Bool, for bundleID: String) {
        mutate(bundleID) { $0.enabled = enabled }
    }

    public func setScope(_ scope: SunsetExtensionScope, granted: Bool, for bundleID: String) {
        guard !scope.isImplicit else { return }
        mutate(bundleID) { record in
            if granted { record.grantedScopes.insert(scope) } else { record.grantedScopes.remove(scope) }
            if scope == .privateWindows { record.inPrivateWindows = granted }
        }
    }

    public func setInPrivate(_ allowed: Bool, for bundleID: String) {
        setScope(.privateWindows, granted: allowed, for: bundleID)
    }

    public func setTerminalWritePolicy(_ policy: TerminalWritePolicy, for bundleID: String) {
        mutate(bundleID) { $0.terminalWritePolicy = policy }
    }

    public func remove(for bundleID: String) {
        grants[bundleID] = nil
        latestObservedPeers[bundleID] = nil
        PrivateJSONStore.save(grants, to: fileURL)
    }

    private func revoke(_ record: inout NativeExtensionGrant, reason: String) {
        record.grantedScopes = SunsetExtensionScope.baselineSet
        record.needsReapproval = true
        record.reapprovalReason = reason
    }

    private func mutate(_ bundleID: String, _ edit: (inout NativeExtensionGrant) -> Void) {
        guard var record = grants[bundleID] else { return }
        edit(&record)
        grants[bundleID] = record
        PrivateJSONStore.save(grants, to: fileURL)
    }
}
