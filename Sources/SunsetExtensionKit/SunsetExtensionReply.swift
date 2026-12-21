public enum SunsetExtensionReply: Codable, Equatable, Sendable {
    case ok
    case manifest(SunsetExtensionManifest)
    case error(String)
}
