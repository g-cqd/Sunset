import SunsetPane
import Testing

@testable import SunsetShell
@testable import SunsetShellModel

/// The owner, 2026-12-02: the row being dragged stayed drawn in its place at full strength, beside the slot opened where
/// it would land. Its place now stays empty until the drop: the row, a selection's rows, a folder's rows.
@MainActor
@Suite("A row dragged leaves its place empty")
struct DraggedAwayTests {
    @Test func `a tab dragged, then the drag over: only it is away, then none`() {
        let tabs = TabsHarness().tabs
        tabs.newTab()
        tabs.newTab()
        let ids = tabs.workspace.items.map(\.id)
        _ = tabs.itemProvider(for: .item(ids[0]))
        #expect(tabs.isDraggedAway(.tab(ids[0])))
        #expect(!tabs.isDraggedAway(.tab(ids[1])))
        tabs.endDrag()
        #expect(!tabs.isDraggedAway(.tab(ids[0])))
    }

    @Test func `a selection dragged: each of its rows is away`() {
        let tabs = TabsHarness().tabs
        tabs.newTab()
        tabs.newTab()
        tabs.newTab()
        let ids = tabs.workspace.items.map(\.id)
        tabs.select(item: ids[2])
        _ = tabs.click(.tab(ids[1]), command: true, shift: false)
        _ = tabs.itemProvider(for: .item(ids[2]))
        #expect(tabs.isDraggedAway(.tab(ids[1])) && tabs.isDraggedAway(.tab(ids[2])))
        #expect(!tabs.isDraggedAway(.tab(ids[0])))
    }

    @Test func `a folder dragged: the rows inside it are away too, not the others`() throws {
        let tabs = TabsHarness().tabs
        tabs.newTab()
        tabs.newTab()
        let ids = tabs.workspace.items.map(\.id)
        tabs.newFolder(with: ids[0])
        let outside = try #require(tabs.keep(item: ids[1], show: false))
        let folder = try #require(
            tabs.favorites.favorites.nodes
                .compactMap { node -> Favorites.NodeID? in
                    if case .folder(let folder) = node { folder.id } else { nil }
                }
                .first
        )
        let inside = try #require(tabs.favorites.favorites.entries.first { $0.id != outside }?.id)
        _ = tabs.itemProvider(for: .entry(folder))
        #expect(tabs.isDraggedAway(.node(folder)) && tabs.isDraggedAway(.node(inside)))
        #expect(!tabs.isDraggedAway(.node(outside)))
    }
}
