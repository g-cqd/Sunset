import Foundation
import SunsetCredentials
import Testing

@Suite("CTX Key-Committing AEAD (Bellare & Hoang, CRYPTO 2022)")
struct KeyCommittingAEADTests {
    @Test func `round-trip preserves plaintext and rejects wrong key, wrong AAD, or tampered commitment`() throws {
        let keyA = Data((0 ..< 32).map { UInt8($0) })
        let keyB = Data((0 ..< 32).map { UInt8(255 - $0) })
        let plaintext = Data("sunset-vault-secret-record".utf8)
        let aad = Data("vault:primary:item-42".utf8)

        let sealed = try KeyCommittingAEAD.seal(plaintext, key: keyA, associatedData: aad)
        let opened = try KeyCommittingAEAD.open(sealed, key: keyA, associatedData: aad)
        #expect(opened == plaintext)

        // Wrong key must fail CTX commitment verification.
        #expect(throws: KeyCommittingAEAD.Error.authenticationFailed) {
            _ = try KeyCommittingAEAD.open(sealed, key: keyB, associatedData: aad)
        }

        // Wrong AAD must fail CTX commitment verification.
        #expect(throws: KeyCommittingAEAD.Error.authenticationFailed) {
            _ = try KeyCommittingAEAD.open(sealed, key: keyA, associatedData: Data("vault:other".utf8))
        }

        // Flipping any bit in the commitment tag must fail authentication.
        var tampered = sealed
        tampered[tampered.count - 1] ^= 0x01
        #expect(throws: KeyCommittingAEAD.Error.authenticationFailed) {
            _ = try KeyCommittingAEAD.open(tampered, key: keyA, associatedData: aad)
        }
    }
}
