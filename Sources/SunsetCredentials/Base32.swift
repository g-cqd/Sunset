internal import AemiKernel
public import Foundation

/// Base32 (RFC 4648) facade over `AemiKernel.Base32`: decoding accepts lowercase, spaces, dashes,
/// and missing padding; encoding emits canonical padded RFC 4648 Base32.
public enum Base32 {
    public struct Invalid: Error, Equatable {}

    public static func decode(_ typed: String) throws(Invalid) -> Data {
        do {
            return Data(try AemiKernel.Base32.decode(typed))
        } catch {
            throw Invalid()
        }
    }

    public static func encode(_ data: Data) -> String {
        AemiKernel.Base32.encode(Array(data))
    }
}
