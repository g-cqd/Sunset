import SunsetPane
import SunsetShellModel
import Testing

/// Dragging a tab across Spaces in the same window (t457): stepping via the sidebar's edge dwell, or dropping onto
/// another Space's icon, moves the tab (live or unloaded) into the destination Space cleanly.
@MainActor
struct SpaceEdgeDragTests {
    private struct Fixture {
        let spaces: SpacesModel
        let first: SpaceModel
        let second: SpaceModel
        let tabs: TabsModel
    }

    private func makeTwoSpaces() -> Fixture {
        let spaces = SpacesModel(makeFavorites: { FavoritesModel() })
        let first = spaces.spaces[0]
        let second = spaces.add(from: first)
        let tabs = TabsModel(space: first)
        tabs.spaces = spaces
        tabs.pinned = spaces.profiles.profile(of: first.space).pinned
        tabs.makeContent = { FakeContent($0 ?? .terminal(directory: nil)) }
        tabs.newTab()
        tabs.newTab()
        tabs.show(space: second)
        tabs.newTab()
        tabs.show(space: first)
        return Fixture(spaces: spaces, first: first, second: second, tabs: tabs)
    }

    @Test func `neighbourSpace stops at ends without wrapping and stepSpaceForDrag slides to the adjacent Space`() {
        let f = makeTwoSpaces()
        #expect(f.tabs.neighbourSpace(in: -1) == nil)
        #expect(f.tabs.neighbourSpace(in: 1) === f.second)
        #expect(!f.tabs.stepSpaceForDrag(in: -1))

        #expect(f.tabs.stepSpaceForDrag(in: 1))
        #expect(f.tabs.space === f.second)
        #expect(f.tabs.neighbourSpace(in: 1) == nil)
        #expect(f.tabs.neighbourSpace(in: -1) === f.first)
    }

    @Test func `dragging a tab, stepping to the next Space mid-drag, and dropping places it in the new Space`() throws {
        let f = makeTwoSpaces()
        let movedID = f.first.tabs.items[0].id
        let movedPane = f.first.tabs.items[0].focused
        let originalContent = try #require(f.first.contents[movedPane])

        _ = f.tabs.itemProvider(for: .item(movedID))
        #expect(f.tabs.dragSourceSpace === f.first)
        #expect(f.tabs.stepSpaceForDrag(in: 1))
        #expect(f.tabs.space === f.second)
        #expect(f.tabs.dragged == .item(movedID), "stepping mid-drag preserves the active drag")

        let targetInSecond = try #require(f.second.tabs.items.first).id
        #expect(f.tabs.canDrop(onto: targetInSecond, action: .moveBefore))
        #expect(f.tabs.dropDragged(onto: targetInSecond, action: .moveBefore))

        #expect(f.first.tabs.items.contains { $0.id == movedID } == false)
        #expect(f.second.tabs.items.first?.id == movedID)
        #expect(f.second.contents[movedPane] === originalContent, "running content transfers without restarting")
        #expect(f.tabs.dragSourceSpace == nil)
    }

    @Test func `dragging a tab across Spaces mid-drag and dropping onto a pane splits it into the new Space`() throws {
        let f = makeTwoSpaces()
        let movedID = f.first.tabs.items[0].id
        let targetPane = try #require(f.second.tabs.items.first?.focused)

        _ = f.tabs.itemProvider(for: .item(movedID))
        #expect(f.tabs.stepSpaceForDrag(in: 1))
        #expect(f.tabs.canDrop(onto: targetPane))
        #expect(f.tabs.dropDragged(onto: targetPane, edge: .right))

        #expect(f.first.tabs.items.contains { $0.id == movedID } == false)
        #expect(f.second.tabs.items.first?.panes.count == 2)
    }

    @Test func `dropping a tab directly onto another Space switches to it and moves the tab there`() throws {
        let f = makeTwoSpaces()
        let movedID = f.first.tabs.items[0].id

        _ = f.tabs.itemProvider(for: .item(movedID))
        #expect(!f.tabs.canDropDragged(ontoSpace: f.first))
        #expect(f.tabs.canDropDragged(ontoSpace: f.second))
        #expect(f.tabs.dropDragged(ontoSpace: f.second))

        #expect(f.tabs.space === f.second)
        #expect(f.first.tabs.items.contains { $0.id == movedID } == false)
        #expect(f.second.tabs.items.last?.id == movedID)
        #expect(f.tabs.selectedID == movedID)
    }

    @Test func `dragging a favorite across Spaces mid-drag releases it into the destination Space`() throws {
        let f = makeTwoSpaces()
        let fav = try #require(f.tabs.keep(item: f.first.tabs.items[0].id))

        _ = f.tabs.itemProvider(for: .entry(fav))
        #expect(f.tabs.stepSpaceForDrag(in: 1))
        #expect(f.tabs.space === f.second)
        #expect(f.tabs.canDropDragged(in: .today(at: f.second.tabs.count)))
        #expect(f.tabs.dropDragged(in: .today(at: f.second.tabs.count)))

        #expect(f.first.favorites.favorites.entry(fav) == nil)
        #expect(f.second.tabs.count == 2)
    }
}
