internal import AemiKernels

/// CRC-32 as zip has it (ISO 3309 / IEEE 802.3): delegated to `AemiKernels.crc32IEEE` (8-way PMULL
/// + 3-stream `__crc32d`, ~76.5 GB/s on Apple Silicon).
package enum CRC32 {
    package static func of(_ bytes: [UInt8]) -> UInt32 {
        guard !bytes.isEmpty else { return 0 }
        return bytes.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else { return 0 }
            return unsafe ~AemiKernels.crc32IEEE(0xFFFF_FFFF, base, count: buf.count)
        }
    }
}
