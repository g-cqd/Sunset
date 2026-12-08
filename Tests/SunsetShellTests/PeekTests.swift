import Foundation
import SunsetPane
import Testing

@testable import SunsetShellModel

/// A peek over a kept page (`docs/design/0010-peek-overlay.md`, the owner's choices of 2026-12-07).
@MainActor @Suite("A peek over a pinned or favourite page")
struct PeekTests {
    @Test func `a peek opens over a kept pane only, one at a time, and closes`() throws {
        let harness = TabsHarness()
        harness.tabs.newTab()
        harness.tabs.newTab()
        let page = try #require(harness.made.first)
        let first = FakeContent()
        #expect(!harness.tabs.openPeek(first, over: page), "a tab of Today")
        let kept = try #require(harness.tabs.keep(item: harness.tabs.workspace.items[0].id))
        harness.tabs.select(entry: kept)
        #expect(harness.tabs.isKept(page))
        #expect(harness.tabs.openPeek(first, over: page))
        let pane = try #require(harness.tabs.pane(of: page))
        let second = FakeContent()
        #expect(harness.tabs.openPeek(second, over: page))
        #expect(first.stopped, "a new peek replaces the one before")
        #expect(harness.tabs.peek(over: pane) === second)
        #expect(harness.tabs.actingContent === second, "the address bar and the commands act on the peek")
        harness.tabs.closePeek(over: pane)
        #expect(harness.tabs.peek(over: pane) == nil)
        #expect(second.stopped)
        #expect(harness.tabs.actingContent === page)
    }

    @Test func `Open in Today puts the peek after the selected tab of Today, shown`() throws {
        let harness = TabsHarness()
        harness.tabs.newTab()
        harness.tabs.newTab()
        harness.tabs.newTab()
        let page = try #require(harness.made.first)
        harness.tabs.select(item: harness.tabs.workspace.items[1].id)
        let kept = try #require(harness.tabs.keep(item: harness.tabs.workspace.items[0].id, show: false))
        let selectedToday = harness.tabs.workspace.selectedIndex
        harness.tabs.select(entry: kept)
        let peek = FakeContent()
        #expect(harness.tabs.openPeek(peek, over: page))
        let pane = try #require(harness.tabs.pane(of: page))
        let count = harness.tabs.workspace.count
        harness.tabs.expandPeek(over: pane)
        #expect(harness.tabs.peek(over: pane) == nil)
        #expect(harness.tabs.workspace.count == count + 1)
        let index = try #require(selectedToday)
        #expect(harness.tabs.content(harness.tabs.workspace.items[index + 1].panes[0]) === peek)
        #expect(!peek.stopped, "the same page, moved")
    }

    @Test func `a swipe back in a peek closes it`() throws {
        let harness = TabsHarness()
        harness.tabs.newTab()
        let page = try #require(harness.made.first)
        let kept = try #require(harness.tabs.keep(item: harness.tabs.workspace.items[0].id))
        harness.tabs.select(entry: kept)
        let peek = FakeContent()
        harness.tabs.openPeek(peek, over: page)
        #expect(harness.tabs.canBackOut(of: peek))
        #expect(harness.tabs.backOut(of: peek))
        #expect(harness.tabs.peek(over: try #require(harness.tabs.pane(of: page))) == nil)
    }
}
