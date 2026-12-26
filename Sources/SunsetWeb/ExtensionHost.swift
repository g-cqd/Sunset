package import AppKit
import Foundation
import Observation
import SunsetRuntime
package import SunsetWebModel
package import WebKit

/// One profile's extensions running: WebKit's controller, persistent and the profile's own, holding each extension installed
/// and on, granted what the person granted at install; in private pages only where allowed. Installed, turned on or off,
/// allowed in private windows or removed while Sunset runs.
@MainActor @Observable package final class ExtensionHost {
    /// What an extension package says of itself, read before it is installed: for the prompt (granted at install).
    package struct Candidate {
        package let source: URL
        package let name: String
        package let version: String
        package let summary: String
        package let permissions: [String]
        package let sites: [String]
        package let icon: NSImage?

        /// What the prompt lists.
        package var lines: [String] {
            ExtensionWording.lines(permissions: permissions, sites: sites)
        }
    }

    @ObservationIgnored package let controller: WKWebExtensionController
    private var store: ExtensionStore
    @ObservationIgnored private var contexts: [UUID: WKWebExtensionContext] = [:]
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private let runtime: Runtime
    /// Bumped when an action changes (its badge, its title): the buttons are drawn again.
    var revision = 0
    @ObservationIgnored package var anchors: [String: NSView] = [:]
    /// The puzzle piece, while an extension chosen from its list opens its popup.
    @ObservationIgnored var popupAnchor: NSView?
    @ObservationIgnored private let delegate = ExtensionControllerDelegate()
    /// Shows an action's popup; by default WebKit's popover under its button. Tests watch it.
    @ObservationIgnored package var presentPopup: (ExtensionActionItem, WKWebExtension.Action) -> Void = { _, _ in }

    /// Its profile: the windows it sees are that profile's.
    @ObservationIgnored let profile: UUID?

    init(root: URL, profile: UUID?, runtime: Runtime = .live) {
        self.profile = profile
        store = ExtensionStore(root: root, profile: profile)
        self.runtime = runtime
        // A profile's own storage for its extensions; the default profile's is WebKit's default (or bundled variant's
        // deterministic store on Sunset WebKit builds, ADR-0125).
        let configuration = profile.map { WKWebExtensionController.Configuration(identifier: $0) } ?? .default()
        configuration.defaultWebsiteDataStore = VariantStore.store(for: profile)
        ExtensionPageShim.install(on: configuration)
        controller = WKWebExtensionController(configuration: configuration)
        delegate.host = self
        controller.delegate = delegate
        presentPopup = { [weak self] item, action in self?.showPopover(of: action, anchoredTo: item.id) }
        loading = runtime.task { @MainActor [weak self] in
            guard let self else { return }
            for entry in store.installed where entry.enabled { await load(entry) }
            isReady = true
        }
    }

    /// What is installed, on or off.
    package var installed: [ExtensionStore.Installed] {
        store.installed
    }

    /// Whether what is installed has loaded (`ready()` has returned).
    package private(set) var isReady = false

    /// Done loading what is installed.
    package func ready() async {
        await loading?.value
    }

    /// Reads a package (a folder, a `.zip`, `.xpi` or `.crx`) for the prompt; refused when WebKit cannot load it.
    package static func read(_ source: URL) async throws -> Candidate {
        let loaded = try await WKWebExtension(resourceBaseURL: loadable(source))
        return Candidate(
            source: source,
            name: loaded.displayName ?? source.deletingPathExtension().lastPathComponent,
            version: loaded.displayVersion ?? loaded.version ?? "",
            summary: loaded.displayDescription ?? "",
            permissions: loaded.requestedPermissions.map(\.rawValue).sorted(),
            sites: loaded.allRequestedMatchPatterns.map(\.string).sorted(),
            icon: loaded.icon(for: CGSize(width: 64, height: 64))
        )
    }

    /// Installs what was read, granted all it asks (the person said yes to the prompt), and runs it.
    @discardableResult
    package func install(_ candidate: Candidate) async throws -> ExtensionStore.Installed {
        let entry = try store.install(
            from: candidate.source,
            name: candidate.name,
            granted: candidate.permissions + candidate.sites
        )
        await load(entry)
        return entry
    }

    package func set(_ id: UUID, enabled: Bool) {
        store.set(id, enabled: enabled)
        guard let entry = store.installed.first(where: { $0.id == id }) else { return }
        if enabled {
            runtime.task { @MainActor [weak self] in await self?.load(entry) }
        } else {
            unload(id)
        }
    }

    package func set(_ id: UUID, inPrivate: Bool) {
        store.set(id, inPrivate: inPrivate)
        contexts[id]?.hasAccessToPrivateData = inPrivate
    }

    /// The windows and tabs WebKit was told of, and the active tab per window.
    @ObservationIgnored var known: [ObjectIdentifier: ExtensionWindow] = [:]
    @ObservationIgnored var knownTabs: [ObjectIdentifier: (tab: ExtensionTab, windowID: ObjectIdentifier)] = [:]
    @ObservationIgnored var activeTabs: [ObjectIdentifier: ExtensionTab] = [:]
    @ObservationIgnored weak var front: ExtensionWindow?

    /// Moves an extension in the order (Settings' list, a button's menu).
    package func moveEntry(_ id: UUID, by offset: Int) {
        store.move(id, by: offset)
    }

    package func moveEntry(_ id: UUID, to index: Int) {
        store.move(id, to: index)
    }

    package func remove(_ id: UUID) {
        unload(id)
        store.remove(id)
    }

    private func load(_ entry: ExtensionStore.Installed) async {
        guard contexts[entry.id] == nil,
            let loaded = try? await WKWebExtension(resourceBaseURL: store.file(of: entry))
        else { return }
        let context = WKWebExtensionContext(for: loaded)
        // One identity for as long as it is installed (its pages' address changed at every launch, and WebKit keeps an
        // extension's storage only for a context with an identifier of its own).
        let identity = entry.id.uuidString.lowercased()
        context.uniqueIdentifier = identity
        if let base = URL(string: "webkit-extension://\(identity)/") { context.baseURL = base }
        Self.grant(entry.granted, in: context, asked: loaded)
        context.hasAccessToPrivateData = entry.inPrivate
        guard (try? controller.load(context)) != nil else { return }
        contexts[entry.id] = context
    }

    func context(of id: UUID) -> WKWebExtensionContext? {
        contexts[id]
    }

    /// The web view configuration for a page of one of this profile's extensions (WebKit shows an extension's page only in a
    /// view made from it), or nil when `url` is no page of theirs.
    func pageConfiguration(for url: URL) -> WKWebViewConfiguration? {
        guard url.scheme == "webkit-extension", let host = url.host()?.lowercased() else { return nil }
        return contexts.values.first { $0.baseURL.host()?.lowercased() == host }?.webViewConfiguration
    }

    /// The name of the extension whose pages are at `host` (its base URL's), if one of this profile's.
    func name(ofPagesAt host: String) -> String? {
        let host = host.lowercased()
        guard let (id, _) = contexts.first(where: { $0.value.baseURL.host()?.lowercased() == host }) else { return nil }
        return store.installed.first { $0.id == id }?.name
    }

    /// Whether any extension action popup panel is currently open (`ExtensionPopupPanel`).
    package static var isShowingPopup: Bool {
        ExtensionPopupPanel.isShowingPopup
    }

    func contextWith(identifier: String) -> WKWebExtensionContext? {
        contexts.values.first { $0.uniqueIdentifier == identifier }
    }

    /// Unloads every active extension context before quit sealing so WebKit closes its `WebExtensions/` SQLite files.
    package func unloadAll() {
        loading?.cancel()
        loading = nil
        for id in Array(contexts.keys) { unload(id) }
    }

    private func unload(_ id: UUID) {
        guard let context = contexts.removeValue(forKey: id) else { return }
        try? controller.unload(context)
    }

    /// A package WebKit loads as it is: a folder or a zip; a `.crx` is turned into its zip, beside it in the temporary folder.
    static func loadable(_ source: URL) throws -> URL {
        var isFolder: ObjCBool = false
        if FileManager.default.fileExists(atPath: source.path, isDirectory: &isFolder), isFolder.boolValue {
            return source
        }
        let zip = try ExtensionPackage.zip(from: Data(contentsOf: source))
        let file = URL(filePath: NSTemporaryDirectory()).appending(path: "sunset-ext-\(UUID().uuidString).zip")
        try zip.write(to: file)
        return file
    }

    /// What was granted at install, each as the manifest named it: API permissions, host patterns, and content-script
    /// match patterns (`allRequestedMatchPatterns`). Existing installs created before content-script patterns were
    /// recorded in `granted` also receive their manifest's content-script match patterns (all patterns in
    /// `allRequestedMatchPatterns` minus `requestedPermissionMatchPatterns`) so MV3 extensions like SafeInCloud can
    /// inject their content scripts without requiring a reinstall.
    static func grant(_ granted: [String], in context: WKWebExtensionContext, asked loaded: WKWebExtension) {
        for permission in loaded.requestedPermissions where granted.contains(permission.rawValue) {
            context.setPermissionStatus(.grantedExplicitly, for: permission)
        }
        let hostOnly = loaded.requestedPermissionMatchPatterns
        for pattern in loaded.allRequestedMatchPatterns {
            let isContentScriptOnly = !hostOnly.contains(pattern)
            if granted.contains(pattern.string) || isContentScriptOnly {
                context.setPermissionStatus(.grantedExplicitly, for: pattern)
            }
        }
    }
}
