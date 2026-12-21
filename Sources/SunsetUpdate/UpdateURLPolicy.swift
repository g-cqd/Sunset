public import Foundation

/// Pins update fetches to GitHub over HTTPS (ADR-0125) so a tampered feed cannot redirect Sunset to arbitrary hosts or
/// plaintext HTTP. Local testing bypasses this only when `$SUNSET_UPDATES_FEED` is explicitly set.
public enum UpdateURLPolicy {
    private static let allowedRepoHostsAndPrefixes: [(host: String, pathPrefix: String)] = [
        ("github.com", "/g-cqd/sunset/"),
        ("api.github.com", "/repos/g-cqd/sunset/")
    ]
    private static let allowedAssetHosts: Set<String> = [
        "release-assets.githubusercontent.com",
        "objects.githubusercontent.com"
    ]

    /// Whether `url` may be fetched by the updater.
    public static func isAllowed(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https",
            url.user == nil,
            url.password == nil,
            url.port == nil || url.port == 443,
            let host = url.host()?.lowercased()
        else { return false }
        let raw = url.absoluteString.lowercased()
        guard !raw.contains("\\"), !raw.contains("%2e"), !raw.contains("%2f"), !raw.contains("%5c") else {
            return false
        }
        // Reject any dot-segment traversal (`..` / `.`) before checking path prefixes (CWE-22).
        let rawPath = url.path(percentEncoded: true)
        for segment in rawPath.split(separator: "/") where segment == ".." || segment == "." {
            return false
        }
        if allowedAssetHosts.contains(host) { return true }
        let normalizedPath = url.standardized.path.lowercased()
        return allowedRepoHostsAndPrefixes.contains { entry in
            host == entry.host && normalizedPath.hasPrefix(entry.pathPrefix)
        }
    }
}
