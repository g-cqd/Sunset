/// The app's answer to a `ControlRequest`: a line of JSON.
public struct ControlReply: Codable, Sendable, Equatable {
    /// A pane, as `list` tells it.
    public struct Pane: Codable, Sendable, Equatable {
        public var id: String
        /// "terminal", "page", "document" or another kind's name.
        public var kind: String
        public var title: String
        public var detail: String?
        /// The window it is in, counting from 0 for the one in front.
        public var window: Int
        /// Shown in its window.
        public var shown: Bool

        public init(id: String, kind: String, title: String, detail: String?, window: Int, shown: Bool) {
            self.id = id
            self.kind = kind
            self.title = title
            self.detail = detail
            self.window = window
            self.shown = shown
        }
    }

    /// A native extension, as `extensions` tells it.
    public struct Extension: Codable, Sendable, Equatable {
        public var id: String
        public var displayName: String
        public var enabled: Bool
        public var paneKinds: [String]
        public var grantedScopes: [String]

        public init(
            id: String,
            displayName: String,
            enabled: Bool,
            paneKinds: [String],
            grantedScopes: [String]
        ) {
            self.id = id
            self.displayName = displayName
            self.enabled = enabled
            self.paneKinds = paneKinds
            self.grantedScopes = grantedScopes
        }
    }

    public var ok: Bool
    public var error: String?
    public var text: String?
    public var panes: [Pane]?
    public var commands: [String]?
    public var extensions: [Extension]?
    /// For `read` of a terminal: the line to read from next (`since`) to get only what came after.
    public var next: Int?

    public init(
        text: String? = nil,
        panes: [Pane]? = nil,
        commands: [String]? = nil,
        extensions: [Extension]? = nil
    ) {
        ok = true
        self.text = text
        self.panes = panes
        self.commands = commands
        self.extensions = extensions
    }

    public static func failure(_ message: String) -> Self {
        var reply = Self()
        reply.ok = false
        reply.error = message
        return reply
    }
}
