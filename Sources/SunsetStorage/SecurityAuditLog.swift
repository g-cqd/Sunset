internal import AemiIO
internal import AemiJSON
public import Foundation

/// Bounded, secret-free, JSON-Lines security event log for enterprise SIEM export (R-OPS-1 / Sprint 3).
/// Records security-relevant lifecycle events (vault unlocks/locks, certificate exceptions, extension installs/refusals,
/// update verifications/refusals, managed-policy clamps) without ever accepting secrets, passwords, cookies, or tokens.
public final class SecurityAuditLog: Sendable {
    /// Structured security event category (SIEM JSONL `kind` field).
    public struct Kind: RawRepresentable, Codable, Equatable, Hashable, Sendable {
        public let rawValue: String

        public init(rawValue: String) {
            self.rawValue = rawValue
        }

        public static func vault(_ event: String) -> Self {
            Self(rawValue: "vault.\(event)")
        }

        public static func web(_ event: String) -> Self {
            Self(rawValue: "web.\(event)")
        }

        public static func update(_ event: String) -> Self {
            Self(rawValue: "update.\(event)")
        }

        public static func policy(_ event: String) -> Self {
            Self(rawValue: "policy.\(event)")
        }
    }

    public struct Entry: Codable, Equatable, Sendable {
        public let timestamp: String
        public let kind: Kind
        public let outcome: String
        /// Short non-sensitive metadata (host, build number, rule key — never secrets or URLs with query strings).
        public let attributes: [String: String]

        public init(timestamp: String, kind: Kind, outcome: String, attributes: [String: String] = [:]) {
            self.timestamp = timestamp
            self.kind = kind
            self.outcome = outcome
            self.attributes = attributes
        }
    }

    /// Maximum log file size in bytes before automatic rotation (`security-audit.jsonl` -> `.1.jsonl`): 1 MiB.
    public static let maximumFileBytes = RotatingLineLog.defaultMaximumFileBytes
    /// Maximum length per attribute value to keep entries strictly bounded.
    public static let maximumAttributeLength = RotatingLineLog.defaultMaximumFieldLength

    public let fileURL: URL
    private let log: RotatingLineLog

    public init(fileURL: URL) {
        self.fileURL = fileURL
        self.log = RotatingLineLog(path: fileURL.path, maximumFileBytes: Self.maximumFileBytes)
    }

    /// Appends one sanitized JSONL entry to `fileURL` (mode `0600`), rotating when `maximumFileBytes` is reached.
    public func record(
        _ kind: Kind,
        outcome: String,
        attributes: [String: String] = [:],
        at timestamp: Date = Date()
    ) {
        let iso = ISO8601DateFormatter().string(from: timestamp)
        let bounded = attributes.mapValues { RotatingLineLog.sanitize($0, maximumLength: Self.maximumAttributeLength) }
        let entry = Entry(
            timestamp: iso,
            kind: kind,
            outcome: RotatingLineLog.sanitize(outcome, maximumLength: Self.maximumAttributeLength),
            attributes: bounded
        )
        var encoder = AemiJSON.JSONEncoder()
        encoder.options.keyOrder = .sorted
        guard let bytes = try? encoder.encodeToBytes(entry) else { return }
        log.appendLine(bytes)
    }

    /// Reads all valid entries currently stored in `fileURL` (for SIEM export or inspection).
    public func readEntries() -> [Entry] {
        let decoder = AemiJSON.JSONDecoder()
        return log.readLines().compactMap { try? decoder.decode(Entry.self, from: $0) }
    }
}
