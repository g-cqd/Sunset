public import Foundation
internal import Security

/// Verifies an incoming `NSXPCConnection` peer using macOS `SecCode` + Mach `audit_token_t` (immune to PID reuse).
public enum PeerIdentityVerifier {
    /// Verifies the peer behind `connection` using its Mach `audit_token_t` (fails closed if unavailable).
    public static func verify(connection: NSXPCConnection) -> VerifiedPeerIdentity? {
        guard let tokenValue = connection.value(forKey: "auditToken") as? NSValue else { return nil }
        var token = audit_token_t()
        unsafe tokenValue.getValue(&token, size: MemoryLayout<audit_token_t>.size)
        let tokenData = withUnsafeBytes(of: &token) { Data($0) }
        return verify(guestAttributes: [kSecGuestAttributeAudit: tokenData])
    }

    static func verify(guestAttributes: [CFString: Any]) -> VerifiedPeerIdentity? {
        var code: SecCode?
        guard unsafe SecCodeCopyGuestWithAttributes(nil, guestAttributes as CFDictionary, [], &code) == errSecSuccess,
            let code
        else { return nil }

        let isValid = SecCodeCheckValidity(code, [], nil) == errSecSuccess

        var staticCode: SecStaticCode?
        guard unsafe SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else {
            return nil
        }

        var infoCF: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation | kSecCSDynamicInformation)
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
