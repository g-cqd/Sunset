// @dl:disable near-clone -- declarative scope catalog entries share the same ScopeDescriptor literal table shape
/// Capability scopes that a native Sunset extension may request and that Sunset's `ExtensionBroker` enforces
/// per-extension, per-call, against a verified Mach `audit_token_t` identity.
///
/// Architectural red lines (Vault XPC, Sunset Keychain group, WebKit `HttpOnly` cookies, Sunset security config)
/// are intentionally absent and cannot be requested.
public enum SunsetExtensionScope: String, Codable, CaseIterable, Hashable, Sendable {
    public enum RiskTier: Int, Codable, Comparable, Sendable {
        case baseline = 0
        case standard = 1
        case elevated = 2

        public static func < (lhs: RiskTier, rhs: RiskTier) -> Bool {
            lhs.rawValue < rhs.rawValue
        }

        public var label: String {
            switch self {
                case .baseline: "Baseline"
                case .standard: "Workspace"
                case .elevated: "Sensitive"
            }
        }
    }

    // Tier 0 — Baseline (implicit when enabled)
    case uiPane = "ui.pane"
    case uiSettings = "ui.settings"
    case uiTheme = "ui.theme"
    case uiDialogs = "ui.dialogs"
    case storageOwn = "storage.own"

    // Tier 1 — Standard workspace & UI integration
    case commandsRegister = "commands.register"
    case shortcutsRegister = "shortcuts.register"
    case filesHandlers = "files.handlers"
    case workspaceRead = "workspace.read"
    case workspaceManage = "workspace.manage"
    case terminalCwdRead = "terminal.cwd.read"
    case documentsRead = "documents.read"
    case documentsWrite = "documents.write"
    case webTabsRead = "web.tabs.read"
    case notificationsPost = "notifications.post"
    case clipboardWrite = "clipboard.write"
    case sidebarSection = "sidebar.section"
    case statusItem = "status.item"

    // Tier 2 — Elevated / sensitive capabilities
    case terminalRead = "terminal.read"
    case terminalWrite = "terminal.write"
    case terminalSpawn = "terminal.spawn"
    case webNavigate = "web.navigate"
    case webContent = "web.content"
    case filesWorkspace = "files.workspace"
    case clipboardRead = "clipboard.read"
    case privateWindows = "private.windows"
    case askBridge = "ask.bridge"

    public var tier: RiskTier {
        descriptor.tier
    }
    public var isImplicit: Bool {
        descriptor.tier == .baseline
    }
    public var displayName: String {
        descriptor.name
    }
    public var consentSummary: String {
        descriptor.summary
    }

    /// Baseline scopes granted automatically to every enabled extension.
    public static let baselineSet: Set<SunsetExtensionScope> = Set(allCases.filter(\.isImplicit))

    private struct ScopeDescriptor {
        let tier: RiskTier
        let name: String
        let summary: String
    }

    private var descriptor: ScopeDescriptor {
        Self.catalog[self] ?? ScopeDescriptor(tier: .elevated, name: rawValue, summary: rawValue)
    }

    private static let catalog: [SunsetExtensionScope: ScopeDescriptor] = [
        .uiPane: .init(
            tier: .baseline,
            name: "Host pane views",
            summary: "Render interactive panes inside Sunset tabs and splits."
        ),
        .uiSettings: .init(
            tier: .baseline,
            name: "Show settings in Sunset",
            summary: "Embed its own preferences view inside Sunset Settings."
        ),
        .uiTheme: .init(
            tier: .baseline,
            name: "Match Sunset appearance",
            summary: "Read Sunset's light/dark theme, accent color, and layout insets."
        ),
        .uiDialogs: .init(
            tier: .baseline,
            name: "Present alerts & file pickers",
            summary: "Ask Sunset to show attributed confirmation alerts and native file panels."
        ),
        .storageOwn: .init(
            tier: .baseline,
            name: "Store extension data",
            summary: "Read and write files inside its own isolated Sunset storage folder."
        ),
        .commandsRegister: .init(
            tier: .standard,
            name: "Add Command Bar actions",
            summary: "Register entries in the Command Bar and New Tab menus."
        ),
        .shortcutsRegister: .init(
            tier: .standard,
            name: "Suggest keyboard shortcuts",
            summary: "Suggest default keyboard shortcuts that you can rebind or disable."
        ),
        .filesHandlers: .init(
            tier: .standard,
            name: "Open matching files & folders",
            summary: "Offer to open supported file extensions or repositories inside Sunset."
        ),
        .workspaceRead: .init(
            tier: .standard,
            name: "Inspect spaces & open tabs",
            summary: "See non-private space names, windows, and tab titles."
        ),
        .workspaceManage: .init(
            tier: .standard,
            name: "Open, split & arrange panes",
            summary: "Open, focus, split, reload, or close panes in your workspace."
        ),
        .terminalCwdRead: .init(
            tier: .standard,
            name: "Read active terminal folder",
            summary: "Read the working directory and foreground process of terminal tabs (not terminal text)."
        ),
        .documentsRead: .init(
            tier: .standard,
            name: "Read open Sunset documents",
            summary: "Read the text of open non-private Sunset documents."
        ),
        .documentsWrite: .init(
            tier: .standard,
            name: "Create & edit Sunset documents",
            summary: "Create or modify Sunset documents through the undo stack."
        ),
        .webTabsRead: .init(
            tier: .standard,
            name: "Read open web tab titles & URLs",
            summary: "See URLs and titles of open non-private web tabs (no cookies or page content)."
        ),
        .notificationsPost: .init(
            tier: .standard,
            name: "Post notifications",
            summary: "Show notifications governed by Sunset's notification settings."
        ),
        .clipboardWrite: .init(
            tier: .standard,
            name: "Copy text to clipboard",
            summary: "Write text to the macOS clipboard when you trigger an action."
        ),
        .sidebarSection: .init(
            tier: .standard,
            name: "Add a Library sidebar section",
            summary: "Display a custom section inside Sunset's Library sidebar."
        ),
        .statusItem: .init(
            tier: .standard,
            name: "Show a status bar item",
            summary: "Display a compact status indicator in Sunset's window chrome."
        ),
        .terminalRead: .init(
            tier: .elevated,
            name: "Read terminal output",
            summary: "Read text from terminal tabs (password prompts with ECHO off are always redacted)."
        ),
        .terminalWrite: .init(
            tier: .elevated,
            name: "Type commands into terminals",
            summary: "Send keystrokes and commands to running shells — equivalent to running commands as you."
        ),
        .terminalSpawn: .init(
            tier: .elevated,
            name: "Launch new terminal commands",
            summary: "Open new visible terminal panes running commands in a chosen folder."
        ),
        .webNavigate: .init(
            tier: .elevated,
            name: "Open & navigate web tabs",
            summary: "Open or navigate non-private web tabs to http/https URLs."
        ),
        .webContent: .init(
            tier: .elevated,
            name: "Interact with granted web pages",
            summary: "Communicate with web pages on explicitly granted origins."
        ),
        .filesWorkspace: .init(
            tier: .elevated,
            name: "Access workspace folders",
            summary: "Receive security-scoped access to folders you open in Sunset."
        ),
        .clipboardRead: .init(
            tier: .elevated,
            name: "Read clipboard contents",
            summary: "Read whatever is currently copied to your clipboard."
        ),
        .privateWindows: .init(
            tier: .elevated,
            name: "Access private windows",
            summary: "Operate inside and observe private windows (off by default)."
        ),
        .askBridge: .init(
            tier: .elevated,
            name: "Send context to Ask sessions",
            summary: "Forward selections, diffs, or diagnostics to local Ask agent sessions."
        )
    ]
}
