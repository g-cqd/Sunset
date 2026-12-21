public import Foundation
internal import Security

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

/// Verifies an incoming `NSXPCConnection` peer using macOS `SecCode` + Mach `audit_token_t` (immune to PID reuse).
public enum PeerIdentityVerifier {
    /// Verifies the peer behind `connection` using its Mach `audit_token_t` (falling back to `processIdentifier`
    /// only if the runtime does not expose the KVC `auditToken` box).
    public static func verify(connection: NSXPCConnection) -> VerifiedPeerIdentity? {
        var attributes: [CFString: Any] = [:]
        if let tokenValue = connection.value(forKey: "auditToken") as? NSValue {
            var token = audit_token_t()
            unsafe tokenValue.getValue(&token, size: MemoryLayout<audit_token_t>.size)
            let tokenData = withUnsafeBytes(of: &token) { Data($0) }
            attributes[kSecGuestAttributeAudit] = tokenData
        } else {
            attributes[kSecGuestAttributePid] = NSNumber(value: connection.processIdentifier)
        }
        return verify(guestAttributes: attributes)
    }

    /// Verifies a running process by `SecCode` guest attributes (`kSecGuestAttributeAudit` or `kSecGuestAttributePid`).
    static func verify(guestAttributes: [CFString: Any]) -> VerifiedPeerIdentity? {
        var code: SecCode?
        guard unsafe SecCodeCopyGuestWithAttributes(nil, guestAttributes as CFDictionary, [], &code) == errSecSuccess,
            let code
        else { return nil }

        let validityStatus = SecCodeCheckValidity(code, [], nil)
        let isValid = validityStatus == errSecSuccess

        var staticCode: SecStaticCode?
        guard unsafe SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else {
            return nil
        }

        var infoCF: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
        guard unsafe SecCodeCopySigningInformation(staticCode, flags, &infoCF) == errSecSuccess,
            let info = infoCF as? [String: Any]
        else { return nil }

        let identifier = info[kSecCodeInfoIdentifier as String] as? String ?? ""
        let team = info[kSecCodeInfoTeamIdentifier as String] as? String
        let cdHashData = info[kSecCodeInfoUnique as String] as? Data ?? Data()
        let cdHash = cdHashData.map { $0 < 16 ? "0\(String($0, radix: 16))" : String($0, radix: 16) }.joined()
        let entitlements = info[kSecCodeInfoEntitlementsDict as String] as? [String: Any] ?? [:]
        let sandboxed = (entitlements["com.apple.security.app-sandbox"] as? Bool) ?? false

        guard !identifier.isEmpty else { return nil }
        return VerifiedPeerIdentity(
            bundleIdentifier: identifier,
            teamIdentifier: team,
            cdHash: cdHash,
            isSandboxed: sandboxed,
            isValid: isValid
        )
    }
}
