import AppKit
import ExtensionFoundation
import ExtensionKit
import SunsetConfig
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetShell
import SwiftUI

/// Settings ▸ Extensions: manages native macOS ExtensionKit extensions alongside Web Extensions.
///
/// Displays every discovered native extension, lets the user approve system extensions via
/// `EXAppExtensionBrowserViewController`, toggle enable/private-window access, review and toggle every requested
/// capability scope individually (grouped with risk badges), configure `terminal.write` confirmation policy, and
/// open the extension's live `"settings"` scene directly inside Sunset Settings.
struct NativeExtensionsSettings: View {
    private let registry = AppNativeExtensions.shared.registry
    @State private var showingSystemBrowser = false
    @State private var expandedBundleID: String?
    var openExtensionSettings: ((String) -> Void)?

    static let topicPrefix = "ext-settings:"

    var body: some View {
        let _ = registry.revision
        Section {
            if registry.extensions.isEmpty {
                Text("No native extensions discovered yet.")
                    .foregroundStyle(.secondary)
            }
            ForEach(registry.extensions) { ext in
                extensionRow(ext)
            }
        } header: {
            HStack {
                Text("Native Extensions")
                Spacer()
                Button("Manage System Extensions\u{2026}") { showingSystemBrowser = true }
            }
        } footer: {
            Text(
                "Native extensions run in isolated processes via macOS ExtensionKit. Each requested capability is enforced by Sunset and can be revoked individually at any time."
            )
            .font(Design.Text.detail)
            .foregroundStyle(.secondary)
        }
        .sheet(isPresented: $showingSystemBrowser) {
            VStack(spacing: 0) {
                HStack {
                    Text("System Extensions").font(.headline)
                    Spacer()
                    Button("Done") { showingSystemBrowser = false }
                }
                .padding(Design.Space.m)
                Divider()
                SystemExtensionBrowserRepresentable()
                    .frame(minWidth: 520, minHeight: 360)
            }
        }
    }

    @ViewBuilder
    private func extensionRow(_ ext: DiscoveredNativeExtension) -> some View {
        let grant = registry.grantStore.grant(for: ext.id)
        let requested = ext.manifest?.requestedScopes ?? []
        VStack(alignment: .leading, spacing: Design.Space.s) {
            extensionHeader(ext, grant: grant)
            extensionBanners(ext, grant: grant, requested: requested)
            extensionCapabilities(ext, grant: grant, requested: requested)
        }
    }

    private func extensionHeader(_ ext: DiscoveredNativeExtension, grant: NativeExtensionGrant?) -> some View {
        let enabled = grant?.enabled ?? false
        let inPrivate = grant?.inPrivateWindows ?? false
        return LabeledContent {
            HStack(spacing: Design.Space.m) {
                if ext.manifest?.hasSettings == true, enabled, let openExtensionSettings {
                    Button("Settings\u{2026}") { openExtensionSettings(Self.topicPrefix + ext.id) }
                }
                Toggle(
                    "In private windows",
                    isOn: Binding(get: { inPrivate }, set: { registry.setInPrivate($0, for: ext.id) })
                )
                .choiceBox()
                .disabled(!enabled)
                Toggle("On", isOn: Binding(get: { enabled }, set: { registry.setEnabled($0, for: ext.id) }))
                    .labelsHidden()
                    .settingSwitch()
            }
        } label: {
            HStack(spacing: Design.Space.s) {
                Image(systemName: ext.symbol).foregroundStyle(.secondary).frame(width: 18)
                VStack(alignment: .leading, spacing: Design.Space.xs) {
                    HStack(spacing: Design.Space.s) {
                        Text(ext.displayName)
                        Text(ext.isBundledFirstParty ? "Bundled" : "External")
                            .font(Design.Text.detail).foregroundStyle(.secondary)
                        if let ver = ext.manifest?.version, !ver.isEmpty {
                            Text("v\(ver)").font(Design.Text.detail).foregroundStyle(.tertiary)
                        }
                    }
                    if let summary = ext.manifest?.summary, !summary.isEmpty {
                        Text(summary).font(Design.Text.detail).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func extensionBanners(
        _ ext: DiscoveredNativeExtension,
        grant: NativeExtensionGrant?,
        requested: [SunsetExtensionScope]
    ) -> some View {
        if grant?.needsReapproval == true {
            HStack(spacing: Design.Space.s) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                Text("Permissions paused: \(grant?.reapprovalReason ?? "identity changed")").font(Design.Text.detail)
                Spacer()
                Button("Re-approve") {
                    let scopes = Set(requested).filter { $0.tier != .elevated }
                    registry.grantStore.approve(bundleIdentifier: ext.id, peer: nil, scopes: scopes, enabled: true)
                }
            }
        }
        if ext.isCircuitTripped {
            HStack(spacing: Design.Space.s) {
                Image(systemName: "exclamationmark.shield").foregroundStyle(.red)
                Text("Paused after repeated crashes").font(Design.Text.detail)
                Spacer()
                Button("Reset") { registry.resetCircuitBreaker(for: ext.id) }
            }
        }
    }

    @ViewBuilder
    private func extensionCapabilities(
        _ ext: DiscoveredNativeExtension,
        grant: NativeExtensionGrant?,
        requested: [SunsetExtensionScope]
    ) -> some View {
        let configurable = requested.filter { !$0.isImplicit }
        if !configurable.isEmpty {
            let grantedCount = configurable.filter { grant?.effectiveScopes.contains($0) == true }.count
            DisclosureGroup(
                "Capabilities (\(grantedCount)/\(configurable.count) granted)",
                isExpanded: Binding(
                    get: { expandedBundleID == ext.id },
                    set: { expandedBundleID = $0 ? ext.id : nil }
                )
            ) {
                VStack(alignment: .leading, spacing: Design.Space.s) {
                    ForEach(configurable, id: \.self) { scope in
                        scopeToggleRow(scope: scope, bundleID: ext.id, grant: grant)
                    }
                    if requested.contains(.terminalWrite), grant?.effectiveScopes.contains(.terminalWrite) == true {
                        Picker(
                            "Terminal typing confirmation",
                            selection: Binding(
                                get: { grant?.terminalWritePolicy ?? .oncePerSession },
                                set: { registry.setTerminalWritePolicy($0, for: ext.id) }
                            )
                        ) {
                            ForEach(TerminalWritePolicy.allCases, id: \.self) { policy in
                                Text(policy.label).tag(policy)
                            }
                        }
                    }
                }
                .padding(.top, Design.Space.xs)
            }
            .font(Design.Text.detail)
        }
    }

    private func scopeToggleRow(
        scope: SunsetExtensionScope,
        bundleID: String,
        grant: NativeExtensionGrant?
    ) -> some View {
        Toggle(
            isOn: Binding(
                get: { grant?.grantedScopes.contains(scope) == true },
                set: { registry.setScope(scope, granted: $0, for: bundleID) }
            )
        ) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Design.Space.xs) {
                    Text(scope.displayName)
                    Text(scope.tier.label)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            Capsule()
                                .fill(
                                    scope.tier == .elevated
                                        ? Color.orange.opacity(0.2)
                                        : Color.secondary.opacity(0.15)
                                )
                        )
                        .foregroundStyle(scope.tier == .elevated ? .orange : .secondary)
                }
                Text(scope.consentSummary)
                    .font(Design.Text.detail)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Hosts an extension's live `"settings"` scene directly inside Sunset Settings when selected in the Settings list.
struct ExtensionSettingsSceneView: View {
    let extensionEntry: DiscoveredNativeExtension
    @State private var reloadGeneration = 0
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Design.Space.s) {
                Image(systemName: extensionEntry.symbol)
                Text("Extensions \u{203A} \(extensionEntry.displayName)")
                    .font(.headline)
                Spacer()
                if let ver = extensionEntry.manifest?.version, !ver.isEmpty {
                    Text("v\(ver)").font(Design.Text.detail).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Design.Space.l)
            .padding(.vertical, Design.Space.m)
            Divider()

            if let errorMessage {
                VStack(spacing: Design.Space.m) {
                    Text("Settings view unavailable").font(.headline)
                    Text(errorMessage).font(Design.Text.detail).foregroundStyle(.secondary)
                    Button("Retry") {
                        self.errorMessage = nil
                        reloadGeneration &+= 1
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ExtensionSceneHostView(
                    identity: extensionEntry.identity,
                    sceneID: SunsetExtensionPointID.settingsSceneID,
                    reloadGeneration: reloadGeneration,
                    bundleID: extensionEntry.id,
                    manifestProvider: { extensionEntry.manifest },
                    onActivate: { _ in errorMessage = nil },
                    onDeactivate: { err in if let err { errorMessage = err.localizedDescription } }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct SystemExtensionBrowserRepresentable: NSViewControllerRepresentable {
    func makeNSViewController(context: Context) -> EXAppExtensionBrowserViewController {
        EXAppExtensionBrowserViewController()
    }

    func updateNSViewController(_ nsViewController: EXAppExtensionBrowserViewController, context: Context) {}
}
