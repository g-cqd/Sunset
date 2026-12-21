/// Hardened wire limits enforcing bounded memory and disk consumption across the XPC boundary.
public enum SunsetExtensionLimits {
    public static let maxControlFrameBytes = 1_048_576
    public static let maxPaneStateBytes = 65_536
    public static let maxPaneStateKeys = 64
    public static let maxConcurrentBrokerCalls = 32
    public static let defaultRPCTimeoutSeconds: Double = 5.0
    public static let dialogRPCTimeoutSeconds: Double = 60.0
}
