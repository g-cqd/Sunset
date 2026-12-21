public import Foundation

/// Host-side XPC endpoint exposed by Sunset to an extension connection.
@objc(SunsetHostXPCChannel)
public protocol SunsetHostXPCChannel {
    func deliverExtensionFrame(
        _ payload: NSData,
        attachment: FileHandle?,
        withReply reply: @escaping @Sendable (NSData?, FileHandle?) -> Void
    )
}
