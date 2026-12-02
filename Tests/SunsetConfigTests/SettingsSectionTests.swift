import Testing

@testable import SunsetConfig

/// The sections and topics of Settings.
@Suite("The sections and topics of Settings") struct SettingsSectionTests {
    let sections = SettingsSection.all

    func options(_ topic: String) -> [String] {
        SettingsSection.topic(topic)?.topic.options.map(\.id) ?? []
    }

    /// Design 0009: the app's sections, then each feature's own.
    @Test func `eight sections, each with its topics`() {
        #expect(
            sections.map(\.title) == [
                "General", "Look and feel", "Windows and tabs", "Privacy and storage", "Terminal", "Web", "Documents",
                "Passwords"
            ]
        )
        #expect(sections.allSatisfy { !$0.symbol.isEmpty && !$0.topics.isEmpty })
        let topics = sections.flatMap(\.topics)
        #expect(Set(topics.map(\.id)).count == topics.count, "a topic's identifier is used twice")
        #expect(topics.allSatisfy { !$0.options.isEmpty && !$0.title.isEmpty }, "a topic with nothing in it")
        #expect(topics.allSatisfy { topic in topic.options.allSatisfy { $0.topic == topic.id } })
    }

    @Test func `every option is in one topic, and the options are the sections'`() {
        let placed = sections.flatMap(\.topics).flatMap(\.options).map(\.id)
        #expect(placed == SettingsOption.all.map(\.id))
        #expect(Set(placed).count == placed.count, "an option is in two topics")
    }

    @Test func `Look and feel orders app-wide topics first then per-feature scopes, each with Light and Dark`() {
        #expect(
            SettingsSection.look.topics.map(\.id) == [
                "appearance.theme", "appearance.tint", "appearance.materials", "appearance.feedback",
                "terminal.colors", "documents.look", "web.look"
            ]
        )
        for scope in ["terminal.colors", "documents.look", "web.look"] {
            let topic = SettingsSection.topic(scope)?.topic
            #expect(topic?.options.contains(where: \.perScheme) == true, "\(scope) must offer Light and Dark")
        }
        var onlyTerminal = Configuration.Features()
        onlyTerminal.documents = false
        onlyTerminal.web = false
        #expect(
            SettingsSection.sections(for: onlyTerminal).first { $0.id == "appearance" }?.topics.map(\.id) == [
                "appearance.theme", "appearance.tint", "appearance.materials", "appearance.feedback",
                "terminal.colors"
            ]
        )
        var onlyWeb = Configuration.Features()
        onlyWeb.terminal = false
        onlyWeb.documents = false
        #expect(
            SettingsSection.sections(for: onlyWeb).first { $0.id == "appearance" }?.topics.map(\.id) == [
                "appearance.theme", "appearance.tint", "appearance.materials", "appearance.feedback",
                "web.look"
            ]
        )
        var onlyDocuments = Configuration.Features()
        onlyDocuments.terminal = false
        onlyDocuments.web = false
        #expect(
            SettingsSection.sections(for: onlyDocuments).first { $0.id == "appearance" }?.topics.map(\.id) == [
                "appearance.theme", "appearance.tint", "appearance.materials", "appearance.feedback",
                "documents.look"
            ]
        )
    }

    @Test func `the terminal's colors, typeface, padding, and cursor are together under Look and feel › Terminal`() {
        let terminal = options("terminal.colors")
        #expect(SettingsSection.topic("terminal.colors")?.section.id == "appearance")
        #expect(terminal.contains("colors.cursor"))
        #expect(terminal.contains("cursor.shape") && terminal.contains("cursor.blink"))
        #expect(terminal.contains("cursor.blinkTimeout"))
        #expect(terminal.contains("font.family") && terminal.contains("window.padding"))
        #expect(SettingsSection.topic("terminal.text") == nil && SettingsSection.topic("terminal.cursor") == nil)
        #expect(
            SettingsSection.terminal.topics.map(\.id) == [
                "terminal.scrolling", "terminal.shell", "privacy.programs", "terminal.advanced"
            ]
        )
    }

    @Test func `what a program may copy is under Terminal, with the terminal's own`() {
        #expect(
            options("privacy.programs") == [
                "terminal.clipboardWrite", "terminal.secureKeyboard", "terminal.fileLinks", "terminal.pasteWarning",
                "terminal.c1Controls"
            ]
        )
        #expect(
            options("privacy.browsing") == [
                "web.historyKeep", "web.clearHistoryOnQuit", "web.keep.siteData", "web.keep.cache", "web.keep.traces",
                "web.privateWindowShares", "web.shareOtherProfiles"
            ]
        )
    }

    /// Padding, spacing and margin settings stay in the file; Settings shows the terminal text's own padding and the floating sidebar's
    /// behaviour only.
    @Test func `no padding, spacing, margin or radius measure in Settings but the terminal text's padding`() {
        let all = SettingsSection.all.flatMap(\.topics).flatMap { $0.first + $0.further }.map(\.id)
        let measures = all.filter { $0.hasPrefix("layout.") || $0 == "sidebar.padding" }
        #expect(measures == ["layout.hideDelay", "layout.revealStripWidth"], "\(measures)")
        #expect(options("terminal.colors").contains("window.padding"))
        #expect(SettingsSection.topic("window.spacing") == nil && SettingsSection.topic("tabs.metrics") == nil)
    }

    @Test func `where the tabs are is one topic; what was found by search is under its section and topic`() {
        #expect(
            options("tabs.placement") == [
                "tabs.mode", "tabs.bar.position", "tabs.bar.autoHide", "tabs.bar.backing", "sidebar.side",
                "sidebar.separators", "sidebar.showOpenInCollapsedFolders"
            ]
        )
        // The sidebar's own (shown, hidden until its edge, its width) are set from the window, not here (n116).
        #expect(["sidebar.enabled", "sidebar.autoHide", "sidebar.width"].allSatisfy { SettingsOption.named($0) == nil })
        #expect(options("window.titleBar") == ["window.dragStrip"], "n115")
        #expect(options("appearance.feedback") == ["appearance.haptics"])
        #expect(SettingsSection.topic("tabs.placement")?.section.title == "Windows and tabs")
        #expect(SettingsSection.heading(of: "terminal.colors") == "Look and feel \u{203A} Terminal")
        #expect(SettingsSection.heading(of: "documents.look") == "Look and feel \u{203A} Documents")
        #expect(SettingsSection.heading(of: "web.look") == "Look and feel \u{203A} Web")
        #expect(SettingsSection.topic("nowhere") == nil && SettingsSection.heading(of: "nowhere") == "nowhere")
    }

    @Test func `a section chosen in the sidebar shows its first topic; a topic shows itself`() {
        #expect(SettingsSection.shown(for: "section:web") == "web.address")
        #expect(SettingsSection.shown(for: "web.downloads") == "web.downloads")
        #expect(SettingsSection.shown(for: "section:none") == nil && SettingsSection.shown(for: nil) == nil)
    }
}
