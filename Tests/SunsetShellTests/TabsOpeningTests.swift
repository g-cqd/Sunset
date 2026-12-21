import SunsetPane
import Testing

@testable import SunsetShell
@testable import SunsetShellModel

@MainActor @Suite("Content opened by other content") struct TabsOpeningTests {
    @Test func `a tab after its opener's, not shown`() throws {
        let harness = TabsHarness()
        harness.tabs.newTab()
        harness.tabs.newTab()
        harness.tabs.select(item: harness.tabs.workspace.items[0].id)
        let opener = try #require(harness.made.first)
        let opened = FakeContent()
        harness.tabs.insertTab(opened, after: opener, show: false)
        #expect(harness.tabs.workspace.count == 3 && harness.tabs.workspace.selectedIndex == 0)
        #expect(harness.tabs.pane(of: opened) == harness.tabs.workspace.items[1].focused)
        #expect(!opened.visible)
    }

    @Test func `a split beside its opener, with the keyboard; in a kept entry, in the entry`() throws {
        let harness = TabsHarness()
        harness.tabs.newTab()
        harness.tabs.newTab()
        let opener = try #require(harness.made.last)
        let opened = FakeContent()
        harness.tabs.split(.right, with: opened, beside: opener)
        #expect(harness.tabs.workspace.items[1].panes.count == 2 && opened.focused)
        harness.tabs.keep(item: harness.tabs.workspace.items[1].id)
        let another = FakeContent()
        harness.tabs.split(.bottom, with: another, beside: opened)
        #expect(harness.tabs.shownItem?.panes.count == 3 && harness.tabs.workspace.count == 1)
    }

    @Test func `an opener that is nowhere gives a tab after the selected one, shown`() {
        let harness = TabsHarness()
        harness.tabs.newTab()
        let opened = FakeContent()
        harness.tabs.split(.right, with: opened, beside: FakeContent())
        #expect(harness.tabs.workspace.count == 2 && harness.tabs.workspace.selectedIndex == 1)
    }

    /// A swipe back in a tab a link opened, before it went anywhere, closes it and shows its opener's page again (the owner,
    /// 2026-12-07); any other tab has nothing to back out to.
    @Test func `backing out of a tab a link opened closes it and shows its opener`() throws {
        let harness = TabsHarness()
        harness.tabs.newTab()
        harness.tabs.newTab()
        let first = harness.tabs.workspace.items[0].id
        harness.tabs.select(item: first)
        let opener = try #require(harness.made.first)
        let opened = FakeContent()
        harness.tabs.insertTab(opened, after: opener, show: true)
        #expect(harness.tabs.workspace.count == 3)
        #expect(harness.tabs.canBackOut(of: opened))
        #expect(!harness.tabs.canBackOut(of: opener), "a tab no link opened")
        #expect(harness.tabs.backOut(of: opened))
        #expect(harness.tabs.workspace.count == 2)
        #expect(harness.tabs.selectedID == first)
        #expect(!harness.tabs.canBackOut(of: opened), "once only")
    }

    @Test func `no backing out once its opener is closed`() throws {
        let harness = TabsHarness()
        harness.tabs.newTab()
        harness.tabs.newTab()
        let opener = try #require(harness.made.first)
        let opened = FakeContent()
        harness.tabs.insertTab(opened, after: opener, show: false)
        harness.tabs.close(item: harness.tabs.workspace.items[0].id)
        #expect(!harness.tabs.canBackOut(of: opened))
        #expect(!harness.tabs.backOut(of: opened))
    }

    @Test func `backing out of a tab opened from a pinned or favorite entry closes it and returns to that entry`()
        throws
    {
        let pinned = FavoritesModel()
        let harness = TabsHarness()
        harness.tabs.pinned = pinned
        harness.tabs.newTab()
        let first = try #require(harness.tabs.workspace.selectedID)
        let pinnedEntry = try #require(harness.tabs.pin(item: first))
        let opener = try #require(harness.made.first)
        let opened = FakeContent()
        harness.tabs.insertTab(opened, after: opener, show: true)
        #expect(harness.tabs.canBackOut(of: opened), "tab opened from a pinned entry can back out")
        #expect(harness.tabs.backOut(of: opened))
        #expect(harness.tabs.shownEntry?.id == pinnedEntry, "returns to the pinned entry")
        #expect(!harness.tabs.canBackOut(of: opened))
    }
}
