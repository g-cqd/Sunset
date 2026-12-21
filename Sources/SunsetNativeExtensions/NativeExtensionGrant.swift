public import SunsetExtensionKit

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
