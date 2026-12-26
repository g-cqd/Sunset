import Testing

@testable import SunsetPane
@testable import SunsetShell
@testable import SunsetShellModel

/// Command-L opens the command bar on the tab's own target (a page's address).
@MainActor @Suite("The command bar opened on a tab")
struct CommandBarTargetTests {
    @Test func `opened on a page, its field holds the page's address; on a terminal, nothing`() {
        let harness = TabsHarness()
        harness.tabs.newTab(PaneDescriptor(kind: "web", state: ["url": "https://example.org/path?q=1"]))
        harness.tabs.toggleBar()
        #expect(harness.tabs.bar?.query == "https://example.org/path?q=1")
        harness.tabs.toggleBar()
        harness.tabs.newTab(PaneDescriptor(kind: PaneDescriptor.terminalKind))
        harness.tabs.toggleBar()
        #expect(harness.tabs.bar?.query == "")
    }

    @Test func `opened on a kept page with an active peek, its field holds the peek's address`() throws {
        let harness = TabsHarness()
        harness.tabs.newTab(PaneDescriptor(kind: "web", state: ["url": "https://kept.example/home"]))
        let keptPage = try #require(harness.made.first)
        let kept = try #require(harness.tabs.keep(item: harness.tabs.workspace.items[0].id))
        harness.tabs.select(entry: kept)
        let peek = FakeContent(PaneDescriptor(kind: "web", state: ["url": "https://peeked.example/article"]))
        #expect(harness.tabs.openPeek(peek, over: keptPage))
        harness.tabs.toggleBar()
        #expect(harness.tabs.bar?.query == "https://peeked.example/article")
    }

    @Test func `ongoing search terms rank ahead of matching tabs while an empty query keeps tabs first`() {
        #expect(CommandBarOrdering.commandBarTypedLeadsTabs(hasNonEmptyQuery: 1, hasTypedAction: 1, hasEngineChip: 0))
        #expect(CommandBarOrdering.commandBarTypedLeadsTabs(hasNonEmptyQuery: 0, hasTypedAction: 1, hasEngineChip: 1))
        #expect(!CommandBarOrdering.commandBarTypedLeadsTabs(hasNonEmptyQuery: 0, hasTypedAction: 1, hasEngineChip: 0))
        #expect(!CommandBarOrdering.commandBarTypedLeadsTabs(hasNonEmptyQuery: 1, hasTypedAction: 0, hasEngineChip: 1))
    }
}
