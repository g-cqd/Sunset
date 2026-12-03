import SunsetCore
import Testing

@testable import SunsetRender

/// CRC-32 (IEEE, reflected `0xEDB88320`) a bit at a time: the reference the PNG's checksums are held to, apart from the kernel that writes them.
private func referenceCRC32(_ bytes: [UInt8]) -> UInt32 {
    var crc: UInt32 = 0xFFFF_FFFF
    for byte in bytes {
        crc ^= UInt32(byte)
        for _ in 0 ..< 8 { crc = crc & 1 == 0 ? crc >> 1 : crc >> 1 ^ 0xEDB8_8320 }
    }
    return ~crc
}

/// Adler-32 (RFC 1950 §9) a byte at a time: the reference for the zlib trailer.
private func referenceAdler32(_ bytes: [UInt8]) -> UInt32 {
    var (a, b): (UInt32, UInt32) = (1, 0)
    for byte in bytes {
        a = (a + UInt32(byte)) % 65521
        b = (b + a) % 65521
    }
    return b << 16 | a
}

@Suite("PNG") struct PNGTests {
    @Test func `the reference checksums give the standard check values`() {
        #expect(referenceCRC32(Array("123456789".utf8)) == 0xCBF4_3926)
        #expect(referenceAdler32(Array("Wikipedia".utf8)) == 0x11E6_0398)
    }

    @Test func `a surface becomes a well-formed PNG`() {
        var surface = Surface(width: 3, height: 2)
        surface.pixels[0] = 0xFF00_00FF  // red
        let bytes = PNG.encode(surface)
        #expect(Array(bytes.prefix(8)) == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        // IHDR: length 13, type, width 3, height 2, 8-bit RGBA.
        #expect(Array(bytes[8 ..< 16]) == [0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52])
        #expect(Array(bytes[16 ..< 24]) == [0, 0, 0, 3, 0, 0, 0, 2])
        #expect(Array(bytes[24 ..< 29]) == [8, 6, 0, 0, 0])
        #expect(Array(bytes.suffix(12)) == [0, 0, 0, 0, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82])
        // The IDAT payload: zlib header, one stored block holding 2 rows of (1 + 12) bytes, whose first pixel is red.
        let idat = 33 + 8
        #expect(Array(bytes[idat ..< idat + 2]) == [0x78, 0x01])
        #expect(bytes[idat + 2] == 1)
        #expect(Array(bytes[idat + 3 ..< idat + 5]) == [26, 0])
        #expect(Array(bytes[idat + 7 ..< idat + 12]) == [0, 255, 0, 0, 255])
    }

    @Test func `checksums folded block by block match the one-shot ones`() {
        let data = (0 ..< 140_000).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) }
        let stream = PNG.zlibStored(data)
        #expect(Array(stream.suffix(4)) == PNG.bigEndian(referenceAdler32(data)), "three stored blocks, one Adler-32")

        var surface = Surface(width: 200, height: 120)
        for index in surface.pixels.indices {
            surface.pixels[index] = UInt32(truncatingIfNeeded: index &* 2_654_435_761)
        }
        let png = PNG.encode(surface)
        // Walk the chunks: each CRC covers its type and data.
        var offset = 8
        while offset < png.count {
            let length = Int(png[offset ..< offset + 4].reduce(UInt32(0)) { $0 << 8 | UInt32($1) })
            let body = Array(png[offset + 4 ..< offset + 8 + length])
            let stored = Array(png[offset + 8 + length ..< offset + 12 + length])
            #expect(stored == PNG.bigEndian(referenceCRC32(body)))
            offset += 12 + length
        }
        #expect(offset == png.count)
    }
}
