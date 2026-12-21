public import Foundation

/// Hardened wire limits enforcing bounded memory and disk consumption across the XPC boundary.
public enum SunsetExtensionLimits {
    /// Maximum serialized JSON frame size for control/RPC messages (1 MiB). Larger payloads use `NSFileHandle`.
    public static let maxControlFrameBytes = 1_048_576
    /// Maximum persisted `PaneDescriptor.state` serialized byte size per pane (64 KiB).
    public static let maxPaneStateBytes = 65_536
    /// Maximum key count in persisted `PaneDescriptor.state`.
    public static let maxPaneStateKeys = 64
    /// Maximum concurrent in-flight broker RPCs per extension connection.
    public static let maxConcurrentBrokerCalls = 32
    /// Default timeout for control RPCs (seconds).
    public static let defaultRPCTimeoutSeconds: Double = 5.0
    /// Extended timeout for user-interactive dialog RPCs (seconds).
    public static let dialogRPCTimeoutSeconds: Double = 60.0
}

/// Extension-side XPC endpoint exposed to Sunset (passes only `NSData` + optional `FileHandle`).
@objc(SunsetExtensionXPCChannel)
public protocol SunsetExtensionXPCChannel {
    func deliverHostFrame(
        _ payload: NSData,
        attachment: FileHandle?,
        withReply reply: @escaping @Sendable (NSData?, FileHandle?) -> Void
    )
}

/// Host-side XPC endpoint exposed by Sunset to an extension connection.
@objc(SunsetHostXPCChannel)
public protocol SunsetHostXPCChannel {
    func deliverExtensionFrame(
        _ payload: NSData,
        attachment: FileHandle?,
        withReply reply: @escaping @Sendable (NSData?, FileHandle?) -> Void
    )
}

/// Factory helpers constructing strictly-scoped `NSXPCInterface` instances with minimal `NSSecureCoding` allowlists.
public enum SunsetXPCInterfaces {
    public static func extensionChannel() -> NSXPCInterface {
        configure(
            protocol: (any SunsetExtensionXPCChannel).self,
            selector: #selector((any SunsetExtensionXPCChannel).deliverHostFrame(_:attachment:withReply:))
        )
    }

    public static func hostChannel() -> NSXPCInterface {
        configure(
            protocol: (any SunsetHostXPCChannel).self,
            selector: #selector((any SunsetHostXPCChannel).deliverExtensionFrame(_:attachment:withReply:))
        )
    }

    private static func configure(protocol proto: Protocol, selector: Selector) -> NSXPCInterface {
        let iface = NSXPCInterface(with: proto)
        let allowed = NSSet(array: [NSData.self, FileHandle.self]) as? Set<AnyHashable> ?? []
        for ofReply in [false, true] {
            iface.setClasses(allowed, for: selector, argumentIndex: 0, ofReply: ofReply)
            iface.setClasses(allowed, for: selector, argumentIndex: 1, ofReply: ofReply)
        }
        return iface
    }
}

/// Size-bounded UTF-8 JSON wire codec for Sunset extension frames.
public enum SunsetExtensionCodec {
    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return e
    }()

    private static let decoder = JSONDecoder()

    public static func encode<T: Encodable>(_ value: T) throws -> NSData {
        let data = try encoder.encode(value)
        guard data.count <= SunsetExtensionLimits.maxControlFrameBytes else {
            throw NSError(
                domain: "studio.aemi.sunset.extension",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Wire frame exceeds limit (\(data.count) > \(SunsetExtensionLimits.maxControlFrameBytes))"
                ]
            )
        }
        return data as NSData
    }

    public static func decode<T: Decodable>(_ type: T.Type, from data: NSData) throws -> T {
        guard data.length <= SunsetExtensionLimits.maxControlFrameBytes else {
            throw NSError(
                domain: "studio.aemi.sunset.extension",
                code: 2,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Incoming frame exceeds limit (\(data.length) > \(SunsetExtensionLimits.maxControlFrameBytes))"
                ]
            )
        }
        return try decoder.decode(type, from: data as Data)
    }

    /// Validates that persisted `PaneDescriptor.state` fits strict key-count and byte-size bounds.
    public static func validatePaneState(_ state: [String: String]) -> Bool {
        guard state.count <= SunsetExtensionLimits.maxPaneStateKeys else { return false }
        guard let encoded = try? encoder.encode(state) else { return false }
        return encoded.count <= SunsetExtensionLimits.maxPaneStateBytes
    }
}
