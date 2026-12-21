/// Cryptographically verified code-signing identity of a peer extension process.
public struct VerifiedPeerIdentity: Equatable, Sendable {
    public var bundleIdentifier: String
    public var teamIdentifier: String?
    public var cdHash: String
    public var isSandboxed: Bool
    public var isValid: Bool

    public init(
        bundleIdentifier: String,
        teamIdentifier: String?,
        cdHash: String,
        isSandboxed: Bool,
        isValid: Bool
    ) {
        self.bundleIdentifier = bundleIdentifier
        self.teamIdentifier = teamIdentifier
        self.cdHash = cdHash
        self.isSandboxed = isSandboxed
        self.isValid = isValid
    }
}
