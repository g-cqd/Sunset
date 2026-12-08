/// Little-endian reading of a file's bytes, every read bounded: a read past the end throws.
package struct ByteReader {
    /// A read went past the end: the file is damaged.
    package struct Short: Error, Equatable, Sendable {}

    private let bytes: [UInt8]
    package private(set) var offset = 0

    package init(_ bytes: [UInt8]) {
        self.bytes = bytes
    }

    package mutating func take(_ count: Int) throws(Short) -> [UInt8] {
        guard count >= 0, count <= bytes.count - offset else { throw Short() }
        defer { offset += count }
        return Array(bytes[offset ..< offset + count])
    }

    package mutating func uint16() throws(Short) -> UInt16 {
        try take(2).reversed().reduce(0) { $0 << 8 | UInt16($1) }
    }

    package mutating func uint32() throws(Short) -> UInt32 {
        try take(4).reversed().reduce(0) { $0 << 8 | UInt32($1) }
    }
}
