public import Foundation
public import SunsetExtensionKit

/// Disk-backed cache of validated `SunsetExtensionManifest` entries so Sunset starts with zero extension spawns.
@MainActor
public final class ExtensionManifestCache {
    public struct Entry: Codable, Equatable, Sendable {
        public var bundleIdentifier: String
        public var version: String
        public var cdHash: String
        public var manifest: SunsetExtensionManifest
    }

    private let fileURL: URL?
    private var entries: [String: Entry] = [:]

    public init(directory: URL? = nil) {
        self.fileURL = directory?.appendingPathComponent("manifests.json")
        let loaded = PrivateJSONStore.load([String: Entry].self, from: fileURL) ?? [:]
        for (key, entry) in loaded {
            if let valid = try? entry.manifest.validated() {
                entries[key] = Entry(
                    bundleIdentifier: entry.bundleIdentifier,
                    version: entry.version,
                    cdHash: entry.cdHash,
                    manifest: valid
                )
            }
        }
    }

    public func manifest(for bundleID: String, cdHash: String? = nil) -> SunsetExtensionManifest? {
        guard let entry = entries[bundleID] else { return nil }
        if let cdHash, !cdHash.isEmpty, entry.cdHash != cdHash { return nil }
        return entry.manifest
    }

    public func store(_ manifest: SunsetExtensionManifest, for bundleID: String, cdHash: String) {
        entries[bundleID] = Entry(
            bundleIdentifier: bundleID,
            version: manifest.version,
            cdHash: cdHash,
            manifest: manifest
        )
        PrivateJSONStore.save(entries, to: fileURL)
    }

    public func invalidate(for bundleID: String) {
        entries[bundleID] = nil
        PrivateJSONStore.save(entries, to: fileURL)
    }
}
