internal import AemiKernels

/// A minimal PNG writer for surfaces: 8-bit RGBA, no filtering and stored (uncompressed) deflate blocks. Large files, but nothing to get wrong, no
/// dependency, and every viewer reads it: for looking at what the renderer drew.
public enum PNG {
    public static func encode(_ surface: Surface) -> [UInt8] {
        var raw: [UInt8] = []
        raw.reserveCapacity((surface.width * 4 + 1) * surface.height)
        let bytes = surface.rgbaBytes
        for row in 0 ..< surface.height {
            raw.append(0)  // filter: none
            raw.append(contentsOf: bytes[row * surface.width * 4 ..< (row + 1) * surface.width * 4])
        }
        var out: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        var header: [UInt8] = []
        header.append(contentsOf: bigEndian(UInt32(surface.width)))
        header.append(contentsOf: bigEndian(UInt32(surface.height)))
        header.append(contentsOf: [8, 6, 0, 0, 0])  // 8 bits, RGBA, deflate, no filter method, no interlace
        chunk("IHDR", header, into: &out)
        chunk("IDAT", zlibStored(raw), into: &out)
        chunk("IEND", [], into: &out)
        return out
    }

    static func bigEndian(_ value: UInt32) -> [UInt8] {
        [
            UInt8(truncatingIfNeeded: value >> 24), UInt8(truncatingIfNeeded: value >> 16),
            UInt8(truncatingIfNeeded: value >> 8), UInt8(truncatingIfNeeded: value)
        ]
    }

    /// One chunk: its length, type, data and the CRC of type and data, folded over both in place (no copy of the data, which for
    /// `IDAT` is the whole image).
    private static func chunk(_ type: String, _ data: [UInt8], into out: inout [UInt8]) {
        let typeBytes = Array(type.utf8)
        out.append(contentsOf: bigEndian(UInt32(data.count)))
        out.append(contentsOf: typeBytes)
        out.append(contentsOf: data)
        let crc = fold(fold(0xFFFF_FFFF, typeBytes[...], with: crcKernel), data[...], with: crcKernel)
        out.append(contentsOf: bigEndian(~crc))
    }

    /// zlib stream of stored blocks (at most 65 535 bytes each) with its Adler-32 trailer.
    static func zlibStored(_ data: [UInt8]) -> [UInt8] {
        var out: [UInt8] = [0x78, 0x01]
        var offset = 0
        var adler: UInt32 = 1
        repeat {
            let length = min(65535, data.count - offset)
            let isLast = offset + length >= data.count
            out.append(isLast ? 1 : 0)
            out.append(UInt8(length & 0xFF))
            out.append(UInt8(length >> 8))
            out.append(UInt8(~length & 0xFF))
            out.append(UInt8((~length >> 8) & 0xFF))
            out.append(contentsOf: data[offset ..< offset + length])
            adler = fold(adler, data[offset ..< offset + length], with: adlerKernel)
            offset += length
        } while offset < data.count
        out.append(contentsOf: bigEndian(adler))
        return out
    }

    static func adler32(_ data: [UInt8]) -> UInt32 { fold(1, data[...], with: adlerKernel) }

    static func crc32(_ data: [UInt8]) -> UInt32 { ~fold(0xFFFF_FFFF, data[...], with: crcKernel) }

    /// A raw checksum update kernel: the running state, the bytes, their count.
    private typealias Kernel = @Sendable (UInt32, UnsafePointer<UInt8>, Int) -> UInt32

    private static let crcKernel: Kernel = { state, base, count in
        unsafe AemiKernels.crc32IEEE(state, base, count: count)
    }
    private static let adlerKernel: Kernel = { state, base, count in
        unsafe AemiKernels.adler32Update(state, base: base, count: count)
    }

    /// `state` carried over `bytes` by `kernel`; no bytes leave it as it is.
    private static func fold(_ state: UInt32, _ bytes: ArraySlice<UInt8>, with kernel: Kernel) -> UInt32 {
        bytes.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress, !buf.isEmpty else { return state }
            return unsafe kernel(state, base, buf.count)
        }
    }
}
