public import ExtensionFoundation
public import Foundation

/// Extension configuration allowing Sunset to fetch the static manifest without launching a UI scene.
public final class SunsetManifestConfiguration: NSObject, AppExtensionConfiguration, @unchecked Sendable {
    private let bridge: SunsetExtensionBridge

    public init(bridge: SunsetExtensionBridge) {
        self.bridge = bridge
    }

    public func accept(connection: NSXPCConnection) -> Bool {
        bridge.accept(connection: connection)
    }
}
