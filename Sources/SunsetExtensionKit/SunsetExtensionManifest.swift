internal import Foundation

/// Static capability manifest returned by an extension during discovery and cached by Sunset keyed on
/// `(bundleIdentifier, version, cdHash)` so Sunset launches with zero extension processes spawned.
public struct SunsetExtensionManifest: Codable, Equatable, Sendable {
    public static let currentProtocolVersion: UInt16 = 1

    public static let maxPaneKinds = 16
    public static let maxCommands = 64
    public static let maxFileHandlers = 32
    public static let maxSettingsKeywords = 64
    public static let maxTitleLength = 120
    public static let maxSummaryLength = 400

    public struct PaneKindSpec: Codable, Equatable, Sendable {
        /// Short stable identifier without `"ext."` prefix (for example `"atelier.git-diff"`).
        public var kind: String
        /// User-facing name (for example `"Git Diff"`).
        public var displayName: String
        /// SF Symbol name for tabs and menus.
        public var symbol: String
        /// Menu title in New Tab / Command Bar (for example `"New Git Diff"`).
        public var newTabTitle: String
        /// Whether this pane kind accepts a directory/repository path on open.
        public var supportsDirectory: Bool

        public init(
            kind: String,
            displayName: String,
            symbol: String,
            newTabTitle: String,
            supportsDirectory: Bool = false
        ) {
            self.kind = kind
            self.displayName = displayName
            self.symbol = symbol
            self.newTabTitle = newTabTitle
            self.supportsDirectory = supportsDirectory
        }
    }

    public struct CommandSpec: Codable, Equatable, Sendable {
        /// Stable command identifier within this extension (for example `"open-active-repo"`).
        public var id: String
        /// Command Bar title.
        public var title: String
        /// Optional secondary hint shown in Command Bar.
        public var subtitle: String?
        /// SF Symbol name.
        public var symbol: String
        /// Optional suggested shortcut string (for example `"cmd+shift+g"`).
        public var defaultShortcut: String?

        public init(
            id: String,
            title: String,
            subtitle: String? = nil,
            symbol: String = "puzzlepiece.extension",
            defaultShortcut: String? = nil
        ) {
            self.id = id
            self.title = title
            self.subtitle = subtitle
            self.symbol = symbol
            self.defaultShortcut = defaultShortcut
        }
    }

    public struct FileHandlerSpec: Codable, Equatable, Sendable {
        /// Target pane kind (must match one of `paneKinds`).
        public var paneKind: String
        /// Lowercased file extensions without leading dot (for example `["diff", "patch"]`).
        public var extensions: [String]
        /// Exact filenames handled (for example `[".git"]`).
        public var filenames: [String]
        /// True when this handler accepts folders (for example Git repositories).
        public var handlesDirectories: Bool

        public init(
            paneKind: String,
            extensions: [String] = [],
            filenames: [String] = [],
            handlesDirectories: Bool = false
        ) {
            self.paneKind = paneKind
            self.extensions = extensions
            self.filenames = filenames
            self.handlesDirectories = handlesDirectories
        }
    }

    public enum ValidationError: Error, Equatable, Sendable, CustomStringConvertible {
        case unsupportedProtocolVersion(UInt16)
        case invalidIdentifier(String)
        case emptyDisplayName
        case fieldTooLong(field: String, max: Int)
        case tooManyItems(field: String, max: Int)
        case duplicateIdentifier(field: String, id: String)
        case unknownFileHandlerPaneKind(String)

        public var description: String {
            switch self {
                case .unsupportedProtocolVersion(let v):
                    "Unsupported extension protocol version \(v) (expected \(SunsetExtensionManifest.currentProtocolVersion))"
                case .invalidIdentifier(let id):
                    "Invalid extension identifier '\(id)'"
                case .emptyDisplayName:
                    "Extension displayName must not be empty"
                case .fieldTooLong(let field, let max):
                    "Manifest field '\(field)' exceeds maximum length \(max)"
                case .tooManyItems(let field, let max):
                    "Manifest field '\(field)' exceeds maximum count \(max)"
                case .duplicateIdentifier(let field, let id):
                    "Duplicate identifier '\(id)' in manifest field '\(field)'"
                case .unknownFileHandlerPaneKind(let kind):
                    "File handler references undeclared paneKind '\(kind)'"
            }
        }
    }

    public var protocolVersion: UInt16
    public var id: String
    public var displayName: String
    public var summary: String
    public var version: String
    public var symbol: String
    public var paneKinds: [PaneKindSpec]
    public var hasSettings: Bool
    public var settingsKeywords: [String]
    public var hasSidebar: Bool
    public var commands: [CommandSpec]
    public var fileHandlers: [FileHandlerSpec]
    public var requestedScopes: [SunsetExtensionScope]

    public init(
        protocolVersion: UInt16 = SunsetExtensionManifest.currentProtocolVersion,
        id: String,
        displayName: String,
        summary: String,
        version: String,
        symbol: String = "puzzlepiece.extension",
        paneKinds: [PaneKindSpec] = [],
        hasSettings: Bool = false,
        settingsKeywords: [String] = [],
        hasSidebar: Bool = false,
        commands: [CommandSpec] = [],
        fileHandlers: [FileHandlerSpec] = [],
        requestedScopes: [SunsetExtensionScope] = [.uiPane, .uiTheme]
    ) {
        self.protocolVersion = protocolVersion
        self.id = id
        self.displayName = displayName
        self.summary = summary
        self.version = version
        self.symbol = symbol
        self.paneKinds = paneKinds
        self.hasSettings = hasSettings
        self.settingsKeywords = settingsKeywords
        self.hasSidebar = hasSidebar
        self.commands = commands
        self.fileHandlers = fileHandlers
        self.requestedScopes = requestedScopes
    }
}

extension SunsetExtensionManifest {
    /// Strict identifier check (`[a-zA-Z0-9][a-zA-Z0-9._-]{0,119}`, no leading dash, no `..`, no path separators).
    public static func isValidSlug(_ value: String) -> Bool {
        guard !value.isEmpty, value.count <= maxTitleLength, !value.hasPrefix("-"), !value.hasPrefix("."),
            !value.contains("..")
        else { return false }
        return value.unicodeScalars.allSatisfy { s in
            (s >= "a" && s <= "z") || (s >= "A" && s <= "Z") || (s >= "0" && s <= "9")
                || s == "." || s == "_" || s == "-"
        }
    }

    /// Validates bounds, identifiers, and cross-references before trusting a manifest from an extension process.
    public func validated() throws(ValidationError) -> SunsetExtensionManifest {
        try validateHeader()
        let declaredKinds = try validatePaneKinds()
        try validateCommands()
        try validateFileHandlers(declaredKinds: declaredKinds)
        return self
    }

    private func validateHeader() throws(ValidationError) {
        guard protocolVersion == Self.currentProtocolVersion else {
            throw .unsupportedProtocolVersion(protocolVersion)
        }
        guard Self.isValidSlug(id) else { throw .invalidIdentifier(id) }
        guard !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw .emptyDisplayName
        }
        guard displayName.count <= Self.maxTitleLength else {
            throw .fieldTooLong(field: "displayName", max: Self.maxTitleLength)
        }
        guard summary.count <= Self.maxSummaryLength else {
            throw .fieldTooLong(field: "summary", max: Self.maxSummaryLength)
        }
        try validateCount(paneKinds.count, max: Self.maxPaneKinds, field: "paneKinds")
        try validateCount(commands.count, max: Self.maxCommands, field: "commands")
        try validateCount(fileHandlers.count, max: Self.maxFileHandlers, field: "fileHandlers")
        try validateCount(settingsKeywords.count, max: Self.maxSettingsKeywords, field: "settingsKeywords")
    }

    private func validateCount(_ count: Int, max: Int, field: String) throws(ValidationError) {
        guard count <= max else { throw .tooManyItems(field: field, max: max) }
    }

    private func validatePaneKinds() throws(ValidationError) -> Set<String> {
        var declared: Set<String> = []
        for pane in paneKinds {
            guard Self.isValidSlug(pane.kind) else { throw .invalidIdentifier(pane.kind) }
            guard pane.displayName.count <= Self.maxTitleLength, pane.newTabTitle.count <= Self.maxTitleLength else {
                throw .fieldTooLong(field: "paneKinds.\(pane.kind)", max: Self.maxTitleLength)
            }
            if !declared.insert(pane.kind).inserted {
                throw .duplicateIdentifier(field: "paneKinds", id: pane.kind)
            }
        }
        return declared
    }

    private func validateCommands() throws(ValidationError) {
        var seen: Set<String> = []
        for cmd in commands {
            guard Self.isValidSlug(cmd.id) else { throw .invalidIdentifier(cmd.id) }
            guard cmd.title.count <= Self.maxTitleLength else {
                throw .fieldTooLong(field: "commands.\(cmd.id).title", max: Self.maxTitleLength)
            }
            if !seen.insert(cmd.id).inserted {
                throw .duplicateIdentifier(field: "commands", id: cmd.id)
            }
        }
    }

    private func validateFileHandlers(declaredKinds: Set<String>) throws(ValidationError) {
        for handler in fileHandlers where !declaredKinds.contains(handler.paneKind) {
            throw .unknownFileHandlerPaneKind(handler.paneKind)
        }
    }
}
