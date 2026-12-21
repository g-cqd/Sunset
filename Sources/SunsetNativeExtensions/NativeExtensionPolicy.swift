public import Foundation
public import SunsetExtensionKit

/// User consent policy for the high-privilege `terminal.write` scope.
public enum TerminalWritePolicy: String, Codable, CaseIterable, Equatable, Sendable {
    case alwaysAsk = "always-ask"
    case oncePerSession = "once-per-session"
    case allow = "allow"

    public var label: String {
        switch self {
            case .alwaysAsk: "Ask every time"
            case .oncePerSession: "Ask once per session"
            case .allow: "Always allow"
        }
    }
}

/// Persisted trust & capability grant record pinned to an extension's cryptographic signing identity.
public struct NativeExtensionGrant: Codable, Equatable, Sendable {
    public var bundleIdentifier: String
    public var pinnedTeamID: String?
    public var pinnedCDHash: String
    public var wasSandboxed: Bool
    public var enabled: Bool
    public var grantedScopes: Set<SunsetExtensionScope>
    public var inPrivateWindows: Bool
    public var terminalWritePolicy: TerminalWritePolicy
    public var needsReapproval: Bool
    public var reapprovalReason: String?

    public init(
        bundleIdentifier: String,
        pinnedTeamID: String?,
        pinnedCDHash: String,
        wasSandboxed: Bool,
        enabled: Bool,
        grantedScopes: Set<SunsetExtensionScope>,
        inPrivateWindows: Bool = false,
        terminalWritePolicy: TerminalWritePolicy = .oncePerSession,
        needsReapproval: Bool = false,
        reapprovalReason: String? = nil
    ) {
        self.bundleIdentifier = bundleIdentifier
        self.pinnedTeamID = pinnedTeamID
        self.pinnedCDHash = pinnedCDHash
        self.wasSandboxed = wasSandboxed
        self.enabled = enabled
        self.grantedScopes = grantedScopes.union(SunsetExtensionScope.baselineSet)
        self.inPrivateWindows = inPrivateWindows
        self.terminalWritePolicy = terminalWritePolicy
        self.needsReapproval = needsReapproval
        self.reapprovalReason = reapprovalReason
    }

    public var effectiveScopes: Set<SunsetExtensionScope> {
        guard enabled else { return [] }
        if needsReapproval { return SunsetExtensionScope.baselineSet }
        var scopes = grantedScopes.union(SunsetExtensionScope.baselineSet)
        if !inPrivateWindows { scopes.remove(.privateWindows) }
        return scopes
    }
}

/// Shared 0700/0600 atomic JSON persistence helper for native extension state files.
enum PrivateJSONStore {
    static func load<T: Decodable>(_ type: T.Type, from fileURL: URL?) -> T? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func save<T: Encodable>(_ value: T, to fileURL: URL?) {
        guard let fileURL else { return }
        let fm = FileManager.default
        let dir = fileURL.deletingLastPathComponent()
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: fileURL, options: .atomic)
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }
}

/// Persists native extension grants and enforces Team ID / CDHash / sandbox-downgrade pinning.
@MainActor
public final class NativeExtensionGrantStore {
    private let fileURL: URL?
    private(set) public var grants: [String: NativeExtensionGrant] = [:]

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
        guard var record = grants[peer.bundleIdentifier] else { return nil }
        if !peer.isValid {
            revoke(&record, reason: "Code signature invalid")
        } else if !isFirstPartyBundled {
            if let pinnedTeam = record.pinnedTeamID, peer.teamIdentifier != pinnedTeam {
                revoke(&record, reason: "Signing team changed")
            } else if record.pinnedTeamID == nil, !record.pinnedCDHash.isEmpty, peer.cdHash != record.pinnedCDHash {
                revoke(&record, reason: "Unsigned or ad-hoc binary changed on disk")
            }
            if record.wasSandboxed && !peer.isSandboxed {
                revoke(&record, reason: "Extension dropped App Sandbox")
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
        let record = NativeExtensionGrant(
            bundleIdentifier: bundleIdentifier,
            pinnedTeamID: peer?.teamIdentifier,
            pinnedCDHash: peer?.cdHash ?? "",
            wasSandboxed: peer?.isSandboxed ?? false,
            enabled: enabled,
            grantedScopes: scopes.union(SunsetExtensionScope.baselineSet),
            inPrivateWindows: inPrivateWindows,
            terminalWritePolicy: grants[bundleIdentifier]?.terminalWritePolicy ?? .oncePerSession,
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
