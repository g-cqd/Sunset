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
        // Reject encoded path-traversal or separator smuggling (`\`, `%2e`, `%2f`, `%5c`, `.`, `..`) in the path only
        // (CWE-22). GitHub's release-asset SAS redirects legitimately carry `%2F` in query parameters such as
        // `rsct=application%2Foctet-stream` and base64 `sig=...%2F...`.
        let rawPath = url.path(percentEncoded: true)
        let lowerPath = rawPath.lowercased()
        guard !lowerPath.contains("\\"),
            !lowerPath.contains("%2e"),
            !lowerPath.contains("%2f"),
            !lowerPath.contains("%5c")
        else {
            return false
        }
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
