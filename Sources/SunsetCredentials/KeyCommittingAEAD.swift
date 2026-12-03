internal import AemiDigest
internal import AemiKernels
internal import CryptoKit
public import Foundation

/// CTX Key-Committing AEAD wrapper over ChaCha20-Poly1305 (Bellare & Hoang, **CRYPTO 2022**;
/// Len, Grubbs & Ristenpart, **USENIX Security 2021** — *Partitioning Oracle Attacks* / invisible
/// salamander mitigation).
///
/// Standard AEAD (AES-GCM, ChaCha20-Poly1305) does not commit to the encryption key: an adversary
/// controlling two keys can craft a single ciphertext valid under both. CTX replaces the raw
/// 16-byte Poly1305 tag `T` with a 32-byte collision-resistant commitment
/// `T* = HMAC-SHA256(key: K, msg: domain || len(N) || N || len(A) || A || T)` verified in constant
/// time via `AemiKernels.constantTimeEqual`, guaranteeing CMT-4 (full key + nonce + AAD + plaintext
/// commitment) while preserving ChaCha20-Poly1305 throughput.
public enum KeyCommittingAEAD {
    private static let domain: [UInt8] = Array("sunset.ctx.chachapoly.v1\0".utf8)
    private static let nonceLength = 12
    private static let polyTagLength = 16
    private static let commitmentLength = 32

    public enum Error: Swift.Error, Equatable, Sendable {
        case invalidKeyLength
        case truncatedEnvelope
        case authenticationFailed
    }

    /// Seals `plaintext` under 32-byte `key` and optional `associatedData` into a key-committing
    /// envelope: `nonce (12 B) || ciphertext || poly1305Tag (16 B) || ctxCommitment (32 B)`.
    public static func seal(
        _ plaintext: Data,
        key: Data,
        associatedData: Data = Data()
    ) throws -> Data {
        guard key.count == 32 else { throw Error.invalidKeyLength }
        let symKey = SymmetricKey(data: key)
        let nonce = ChaChaPoly.Nonce()
        let box = try ChaChaPoly.seal(plaintext, using: symKey, nonce: nonce, authenticating: associatedData)
        let nonceBytes = Array(nonce)
        let tagBytes = Array(box.tag)
        let commitment = computeCommitment(
            key: Array(key),
            nonce: nonceBytes,
            associatedData: Array(associatedData),
            tag: tagBytes
        )
        var out = Data()
        out.reserveCapacity(nonceLength + box.ciphertext.count + polyTagLength + commitmentLength)
        out.append(contentsOf: nonceBytes)
        out.append(box.ciphertext)
        out.append(contentsOf: tagBytes)
        out.append(contentsOf: commitment)
        return out
    }

    /// Opens a key-committing envelope, verifying the CTX commitment in constant time *before*
    /// returning plaintext so distinct keys can never accept the same ciphertext.
    public static func open(
        _ envelope: Data,
        key: Data,
        associatedData: Data = Data()
    ) throws -> Data {
        guard key.count == 32 else { throw Error.invalidKeyLength }
        let minSize = nonceLength + polyTagLength + commitmentLength
        guard envelope.count >= minSize else { throw Error.truncatedEnvelope }

        let bytes = Array(envelope)
        let ctStart = nonceLength
        let tagStart = bytes.count - commitmentLength - polyTagLength
        let cmtStart = bytes.count - commitmentLength

        let nonceSlice = Array(bytes[0 ..< ctStart])
        let ciphertext = Data(bytes[ctStart ..< tagStart])
        let tagSlice = Array(bytes[tagStart ..< cmtStart])
        let presentedCommitment = Array(bytes[cmtStart ..< bytes.count])

        let expectedCommitment = computeCommitment(
            key: Array(key),
            nonce: nonceSlice,
            associatedData: Array(associatedData),
            tag: tagSlice
        )
        let commitmentMatches = presentedCommitment.withUnsafeBufferPointer { a in
            expectedCommitment.withUnsafeBufferPointer { b in
                guard let pa = a.baseAddress, let pb = b.baseAddress else { return false }
                return AemiKernels.constantTimeEqual(pa, pb, count: commitmentLength)
            }
        }
        guard commitmentMatches else { throw Error.authenticationFailed }

        do {
            let nonce = try ChaChaPoly.Nonce(data: nonceSlice)
            let box = try ChaChaPoly.SealedBox(nonce: nonce, ciphertext: ciphertext, tag: Data(tagSlice))
            return try ChaChaPoly.open(box, using: SymmetricKey(data: key), authenticating: associatedData)
        } catch {
            throw Error.authenticationFailed
        }
    }

    private static func computeCommitment(
        key: [UInt8],
        nonce: [UInt8],
        associatedData: [UInt8],
        tag: [UInt8]
    ) -> [UInt8] {
        var msg: [UInt8] = []
        msg.reserveCapacity(domain.count + 16 + nonce.count + associatedData.count + tag.count)
        msg.append(contentsOf: domain)
        appendLE64(UInt64(nonce.count), to: &msg)
        msg.append(contentsOf: nonce)
        appendLE64(UInt64(associatedData.count), to: &msg)
        msg.append(contentsOf: associatedData)
        msg.append(contentsOf: tag)
        return ContentDigest.hmacSHA256(key: key, message: msg)
    }

    @inline(__always)
    private static func appendLE64(_ value: UInt64, to buf: inout [UInt8]) {
        var v = value.littleEndian
        withUnsafeBytes(of: &v) { buf.append(contentsOf: $0) }
    }
}
