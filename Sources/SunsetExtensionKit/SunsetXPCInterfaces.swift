public import Foundation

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
