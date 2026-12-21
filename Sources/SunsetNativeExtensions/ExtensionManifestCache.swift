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

/// 3-strikes circuit breaker preventing a crashing extension from fork-bombing Sunset.
public struct ExtensionCircuitBreaker: Sendable {
    public let maxCrashes: Int
    public let windowSeconds: TimeInterval
    private var history: [String: [Date]] = [:]
    private var tripped: Set<String> = []

    public init(maxCrashes: Int = 3, windowSeconds: TimeInterval = 30) {
        self.maxCrashes = maxCrashes
        self.windowSeconds = windowSeconds
    }

    /// Records a crash at `now` and returns `true` if the circuit breaker is now tripped.
    @discardableResult
    public mutating func recordCrash(for bundleID: String, at now: Date = Date()) -> Bool {
        var dates = (history[bundleID] ?? []).filter { now.timeIntervalSince($0) <= windowSeconds }
        dates.append(now)
        history[bundleID] = dates
        if dates.count >= maxCrashes {
            tripped.insert(bundleID)
            return true
        }
        return false
    }

    public func isTripped(for bundleID: String) -> Bool {
        tripped.contains(bundleID)
    }

    /// Clears the tripped state after explicit user confirmation ("Reload").
    public mutating func reset(for bundleID: String) {
        tripped.remove(bundleID)
        history[bundleID] = nil
    }
}
