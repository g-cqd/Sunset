import SunsetAppCore
import SunsetConfig
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetPane
import SunsetShell
import SunsetShellBridge
import SwiftUI

/// The page of the settings in a pane: the options of the topic shown, or what the search finds under each option's section
/// and topic. Edits go to the file (saved a moment after the last change) and the windows follow at once; a hand edit of the
/// file shows up here too. With no docked sidebar showing the list of sections and topics, the page has it at its side, with a
/// search field.
struct SettingsPage: View {
    @Bindable var content: SettingsContent
    let context: PaneViewContext
    private let config = AppConfiguration.shared

    /// The profile chosen at the top, if one is.
    private var scoped: ProfileSettingsStore? {
        guard let id = content.scope,
            let profile = AppSpaces.all.profiles.profiles.first(where: { $0.profile.id == id })
        else { return nil }
        return ProfileSettingsStore(profile: profile, profiles: AppSpaces.all.profiles)
    }

    /// Where the rows read and write: the profile chosen, or all profiles.
    private var store: any SettingsStore {
        scoped ?? config
    }

    private static let entries = SettingsOption.all.map(\.entry)
    private static let byID = Dictionary(
        SettingsOption.all.map { ($0.id, $0) },
        uniquingKeysWith: { first, _ in first }
    )
    private var results: [SettingsOption] {
        let features = config.configuration.features
        return SettingsSearch.matches(content.query, in: Self.entries)
            .compactMap { Self.byID[$0.id] }
            // The settings of a scope that is off are not found.
            .filter { SettingsSection.showsTopic($0.topic, features) }
    }

    private var matchingNativeExtensions: [DiscoveredNativeExtension] {
        guard scoped == nil else { return [] }
        let needle = content.query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return [] }
        return AppNativeExtensions.shared.registry.extensionsWithSettings.filter { ext in
            let keywords = (ext.manifest?.settingsKeywords ?? []).joined(separator: " ")
            let hay = "\(ext.displayName) \(ext.manifest?.summary ?? "") \(keywords)".lowercased()
            return hay.contains(needle)
        }
    }
    /// The look the look settings edit (design 0009): the one chosen, else the one on screen.
    private var editing: SchemeEditing {
        content.editing ?? (config.isLight ? .light : .dark)
    }
    /// The topic shown has look settings: the scheme switch is over them.
    private var showsSchemes: Bool {
        scoped == nil && !content.isSearching
            && (SettingsSection.topic(content.topic)?.topic.options.contains { $0.perScheme } ?? false)
    }
    private var ownList: Bool {
        content.tabs?.settingsListInPage(sidebarDocked: config.configuration.sidebarDocked) ?? true
    }

    var body: some View {
        // Too narrow for the list beside the page, the list is a menu over it.
        ListBesidePage(context: context) { narrow in laidOut(narrow: narrow) }
            .simultaneousGesture(TapGesture().onEnded { content.onFocusRequest() })
    }

    private func laidOut(narrow: Bool) -> some View {
        HStack(spacing: 0) {
            if ownList, narrow {
                VStack(spacing: Design.Space.s) {
                    HStack(spacing: Design.Space.s) {
                        SettingsTopicMenu(content: content, features: config.configuration.features)
                        TextField("Search Settings", text: $content.query).textFieldStyle(.plain).fieldSurface()
                    }
                    .padding(Design.Space.m)
                    Divider()
                    page
                }
            } else if ownList {
                VStack(spacing: Design.Space.s) {
                    TextField("Search Settings", text: $content.query).textFieldStyle(.plain).fieldSurface()
                    ScrollView {
                        SettingsTopicList(content: content, layout: ShellSettings(config.configuration).layout)
                    }
                    .bouncesOnlyWhenScrolling()
                    .scrollIndicators(.never)
                }
                .padding(Design.Space.m)
                .frame(width: Design.Size.settingsList)
                Divider()
                page
            } else {
                page
            }
        }
    }

    @ViewBuilder
    private var page: some View {
        if !content.isSearching,
            content.topic.hasPrefix(NativeExtensionsSettings.topicPrefix),
            let ext = AppNativeExtensions.shared.registry.extensionEntry(
                forBundleID: String(content.topic.dropFirst(NativeExtensionsSettings.topicPrefix.count))
            )
        {
            ExtensionSettingsSceneView(extensionEntry: ext)
        } else {
            standardFormPage
        }
    }

    private var standardFormPage: some View {
        Form {
            ScopeRow(content: content)
            if showsSchemes {
                Section {
                    SchemeSwitch(
                        content: content,
                        config: store,
                        editing: editing,
                        layout: ShellSettings(config.configuration).layout
                    )
                }
            }
            if content.isSearching {
                // Searched once a keystroke, then grouped: the results were searched again for each topic shown.
                let found = results
                let extMatches = matchingNativeExtensions
                let byTopic = Dictionary(grouping: found, by: \.topic)
                if found.isEmpty && extMatches.isEmpty { ContentUnavailableView.search(text: content.query) }
                if !extMatches.isEmpty {
                    Section("Extensions") {
                        ForEach(extMatches) { ext in
                            Button {
                                content.show(NativeExtensionsSettings.topicPrefix + ext.id)
                            } label: {
                                Label(ext.displayName, systemImage: ext.symbol)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                ForEach(SettingsSearch.panes(of: found.map(\.entry)), id: \.self) { topic in
                    Section(SettingsSection.heading(of: topic)) { rows(byTopic[topic] ?? []) }
                }
            } else if let shown = SettingsSection.topic(content.topic) {
                // A topic of measures only (the floating sidebar's) shows them at once: a page with only More is empty.
                let plain = shown.topic.first.isEmpty ? shown.topic.further : shown.topic.first
                let heading = shown.section.title + " \u{203A} " + shown.topic.title
                blocks(SettingsBlock.blocks(applying(plain)), heading: heading)
                // The measures and the finer choices a level down.
                if !shown.topic.first.isEmpty, !shown.topic.further.isEmpty {
                    // The finer choices inside the fold, right under it, each group under its heading (in sections of
                    // their own they were far from it).
                    Section {
                        DisclosureGroup("More", isExpanded: $content.showsMore) {
                            FoldContent {
                                ForEach(SettingsBlock.blocks(applying(shown.topic.further))) { block in
                                    if let title = block.title {
                                        Text(title).font(Design.Text.body.weight(.semibold))
                                            .padding(.top, Design.Space.s)
                                    }
                                    rows(block.options)
                                }
                            }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        // Every setting that turns something on or off is a switch, wherever its row puts it.
        .settingSwitch()
        .scrollContentBackground(.hidden)
        .frame(maxWidth: Design.Size.settingsPage)
        .frame(maxWidth: .infinity)
    }

    /// Each block a section: a group under its heading, a list under its title with its note under it; the page's
    /// heading above the first.
    private func blocks(_ blocks: [SettingsBlock], heading: String?) -> some View {
        ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
            if block.isList, let list = block.options.first, list.ownsSections {
                // Its own sections, one a thing (the profiles), the page's heading over the first.
                SettingsRow.list(list, config: store, heading: index == 0 ? heading : nil)
            } else {
                section(block, index: index, heading: heading)
            }
        }
    }

    private func section(_ block: SettingsBlock, index: Int, heading: String?) -> some View {
        Section {
            if block.isList, let list = block.options.first {
                SettingsRow.list(list, config: store)
                // Its note right under it when other rows follow it, else under the section.
                if block.options.count > 1, let note = list.note {
                    Text(RichText.attributed(note)).font(Design.Text.detail).foregroundStyle(.secondary)
                }
                rows(Array(block.options.dropFirst()))
            } else {
                rows(block.options)
            }
        } header: {
            SettingsBlockHeader(page: index == 0 ? heading : nil, block: block)
        } footer: {
            if block.isList, block.options.count == 1, let note = block.options.first?.note {
                Text(RichText.attributed(note)).font(Design.Text.detail).foregroundStyle(.secondary)
            }
        }
    }

    /// The options that act under the configuration now; a group left empty is not shown.
    private func applying(_ options: [SettingsOption]) -> [SettingsOption] {
        // With a profile chosen, only what a profile can set; a look setting as it is in the scheme shown.
        let inLook = editing.isLight ? store.configuration.inLight() : store.configuration
        let shown = scoped == nil ? inLook : store.configuration
        return options.filter { $0.isShown(in: shown) && (scoped == nil || $0.isProfileSetting) }
    }

    private func rows(_ options: [SettingsOption]) -> some View {
        // A choice that acts only under another is shown under it only.
        ForEach(applying(options)) { option in
            // A per-profile store sets no light values: only the app's.
            if scoped == nil, Configuration.hasSchemeValues(option.id) {
                SchemeSettingsRow(option: option, config: store, editing: editing)
            } else {
                SettingsRow(option: option, config: store)
            }
            if let scoped, scoped.isOwn(option) { OwnSettingRow(store: scoped, option: option) }
        }
    }
}
