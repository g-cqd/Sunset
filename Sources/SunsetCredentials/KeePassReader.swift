import SunsetStorage

/// A KeePass file's bytes, read as `ByteReader` reads them: a read past the end is a damaged file.
struct KeePassReader {
    private var bytes: ByteReader

    init(_ bytes: [UInt8]) {
        self.bytes = ByteReader(bytes)
    }

    var offset: Int {
        bytes.offset
    }

    mutating func take(_ count: Int) throws(KeePassFile.Failure) -> [UInt8] {
        do { return try bytes.take(count) } catch { throw .damaged }
    }

    mutating func uint16() throws(KeePassFile.Failure) -> UInt16 {
        do { return try bytes.uint16() } catch { throw .damaged }
    }

    mutating func uint32() throws(KeePassFile.Failure) -> UInt32 {
        do { return try bytes.uint32() } catch { throw .damaged }
    }
}
