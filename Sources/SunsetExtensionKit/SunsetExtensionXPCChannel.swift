public import Foundation

/// Extension-side XPC endpoint exposed to Sunset (passes only `NSData` + optional `FileHandle`).
@objc(SunsetExtensionXPCChannel)
public protocol SunsetExtensionXPCChannel {
    func deliverHostFrame(
        _ payload: NSData,
        attachment: FileHandle?,
        withReply reply: @escaping @Sendable (NSData?, FileHandle?) -> Void
    )
}
