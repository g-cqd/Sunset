// @dl:disable near-clone -- Settings scope badge capsule layout mirrors CommandBar chip badge tokens
import SunsetConfig
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetShell
import SwiftUI

/// Settings ▸ Extensions: manages native macOS ExtensionKit extensions alongside Web Extensions.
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
                    Text("System Extensions").font(Design.Text.title)
                    Spacer()
                    Button("Done") { showingSystemBrowser = false }
                }
                .padding(Design.Space.m)
                Divider()
                SystemExtensionBrowserView()
                    .frame(minWidth: Design.Width.commandBar, minHeight: Design.Width.panel)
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
                    isOn: Binding(
                        get: { inPrivate },
                        set: {
                            registry.setInPrivate($0, for: ext.id)
                            AppNativeExtensions.shared.broadcastGrantedScopes(for: ext.id)
                        }
                    )
                )
                .choiceBox()
                .disabled(!enabled)
                Toggle(
                    "On",
                    isOn: Binding(
                        get: { enabled },
                        set: {
                            registry.setEnabled($0, for: ext.id)
                            AppNativeExtensions.shared.broadcastGrantedScopes(for: ext.id)
                        }
                    )
                )
                .labelsHidden()
                .settingSwitch()
            }
        } label: {
            HStack(spacing: Design.Space.s) {
                Image(systemName: ext.symbol).foregroundStyle(.secondary).frame(width: Design.Size.glyphFrame)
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
                    registry.reapprove(bundleID: ext.id, scopes: scopes)
                    AppNativeExtensions.shared.broadcastGrantedScopes(for: ext.id)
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
}

extension NativeExtensionsSettings {
    private func scopeToggleRow(
        scope: SunsetExtensionScope,
        bundleID: String,
        grant: NativeExtensionGrant?
    ) -> some View {
        Toggle(
            isOn: Binding(
                get: { grant?.grantedScopes.contains(scope) == true },
                set: {
                    registry.setScope(scope, granted: $0, for: bundleID)
                    AppNativeExtensions.shared.broadcastGrantedScopes(for: bundleID)
                }
            )
        ) {
            VStack(alignment: .leading, spacing: Design.Space.hair) {
                HStack(spacing: Design.Space.xs) {
                    Text(scope.displayName)
                    Text(scope.tier.label)
                        .font(Design.Text.tiny.weight(.semibold))
                        .padding(.horizontal, Design.Space.xs)
                        .padding(.vertical, Design.Space.hair)
                        .background(
                            Capsule()
                                .fill(
                                    scope.tier == .elevated
                                        ? Color.orange.opacity(Design.Fill.target)
                                        : Color.secondary.opacity(Design.Fill.open)
                                )
                        )
                        .foregroundStyle(scope.tier == .elevated ? .orange : .secondary)
                }
                Text(scope.consentSummary)
                    .font(Design.Text.detail)
                    .foregroundStyle(.secondary)
            }
        }
        .choiceBox()
        .disabled(grant == nil || grant?.enabled != true || grant?.needsReapproval == true)
    }
}
