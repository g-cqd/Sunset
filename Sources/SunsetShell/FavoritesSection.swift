import SunsetMetrics
import SunsetPane
import SwiftUI
import UniformTypeIdentifiers

/// The Favorites at the top of the sidebar: kept entries and folders, then a thin line above the window's own tabs. A click opens an entry and
/// shows it; while it is open its row has a faint fill and a minus that unloads it; one that is not open has no fill and an x that removes it.
struct FavoritesSection: View {
    let tabs: TabsModel
    let settings: ShellSettings
    let layout: ShellSettings.Layout
    /// The row a drag is over, and whether it would land after it.
    @State private var drop: (owner: Favorites.NodeID, place: TabDropAction)?
    @State private var sizes: [Favorites.NodeID: CGSize] = [:]
    /// The gap a dragged tab is over, named by the row under it: the rows beside it make room, as Today's do.
    @State private var gapRoom: Favorites.NodeID?

    /// One view: the rows, then their line. As two, a modifier on the section (a measure) laid them over each other, the
    /// line across the rows.
    var body: some View {
        VStack(spacing: layout.tabSpacing) { rowsAndLine }
            // A drag that ended leaves no room made: a gap or a row it was over may have gone without being told.
            .onChange(of: tabs.dragTargets == nil) { _, ended in
                if ended {
                    gapRoom = nil
                    drop = nil
                }
            }
    }

    @ViewBuilder private var rowsAndLine: some View {
        let favorites = tabs.favorites.favorites
        if !favorites.isEmpty {
            // The tree's rows are the tabs' rows: their height and their spacing. Between two rows, and at the top and
            // the bottom, a gap that takes a drop.
            let shown =
                favorites.rows(
                    selected: tabs.workspace.selectedEntry,
                    showOpenInCollapsed: settings.sidebar.showOpenInCollapsedFolders
                )
                .filter { row in
                    if case .entry(let entry) = favorites.node(row.id) { return tabs.shows(entry) }
                    return true
                }
            let open = openGap(rows: shown.map(\.id))
            VStack(spacing: 0) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, row in
                    GapDrop(
                        above: row.id,
                        at: index,
                        open: open,
                        place: tabs.favoritesGap(index),
                        tabs: tabs,
                        layout: layout,
                        gapRoom: $gapRoom
                    )
                    Group {
                        switch favorites.node(row.id) {
                            case .entry(let entry): entryRow(entry)
                            case .folder(let folder): FolderRow(tabs: tabs, folder: folder, layout: layout)
                            case nil: EmptyView()
                        }
                    }
                    // Dragged, or inside a folder dragged: its place stays, empty.
                    .draggedAway(tabs.isDraggedAway(.node(row.id)))
                    .padding(.leading, Double(row.level) * Design.Space.l)
                    // A folder's rows slide out from under it as it unfolds, back as it folds.
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                GapDrop(
                    tabs: tabs,
                    layout: layout,
                    place: tabs.favoritesGap(shown.count),
                    between: false,
                    opened: open == shown.count ? layout.openedGap : 0
                )
            }
            .animation(layout.smooth, value: open)
        }
        FavoritesLine(tabs: tabs, layout: layout, visible: tabs.linesShown.afterFavorites)
    }

    /// The gap that opens where the dragged tab would land (`RowMakingRoom`).
    private func openGap(rows: [Favorites.NodeID]) -> Int? {
        RowMakingRoom.gap(
            rows: rows,
            gap: gapRoom,
            drop: drop,
            dragged: tabs.dragged.flatMap { if case .entry(let entry) = $0 { entry } else { nil } }
        )
    }

    private func entryRow(_ entry: Favorites.Entry) -> some View {
        entryLook(entry)
            .overlay(alignment: .topLeading) {
                // Its command was not run: something other than Sunset wrote it.
                if tabs.favorites.unconfirmed.contains(entry.id) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .font(.system(size: Design.Symbol.badge, weight: Design.Symbol.weight))
                        .foregroundStyle(.orange)
                        .help("Its command was not written by Sunset and was not run. Edit Command\u{2026} to see it.")
                        .offset(x: 2, y: 1)
                }
            }
            .awayDot(tabs.isAway(entry: entry), iconCentre: layout.tabPaddingLeading + Design.Size.glyphFrame / 2)
            .onGeometryChange(for: CGSize.self, of: \.size) { sizes[entry.id] = $0 }
            .hoverPreview(tabs, entry: entry.id)
            .overlay {
                DropVeil<RoundedRectangle>
                    .entryOverlay(
                        id: entry.id,
                        // Before or after: the rows make room (`RowMakingRoom`); no line.
                        active: drop.flatMap { if case .split = $0.place { $0 } else { nil } },
                        cornerRadius: layout.tabRadius,
                        vertical: true,
                        gapOffset: layout.gapMarkOutset
                    )
            }
            .rowDragAndDrop(tabs, row: .node(entry.id), owner: entry.id, size: sizes[entry.id], active: $drop)
            .inkedContextMenu { entryMenu(entry) }
    }

    /// A split entry as a split tab is drawn; else one row.
    @ViewBuilder private func entryLook(_ entry: Favorites.Entry) -> some View {
        if (entry.open?.panes.count ?? entry.home.layout.panes.count) > 1 {
            EntryGroupRow(
                entry: entry,
                tabs: tabs,
                selected: tabs.workspace.selectedEntry == entry.id,
                layout: layout,
                marked: tabs.isMarked(.node(entry.id))
            )
        } else {
            singleRow(entry)
        }
    }

    private func singleRow(_ entry: Favorites.Entry) -> some View {
        SidebarRow(
            model: entry.open.flatMap { tabs.favorites.contents[$0.focused] },
            selected: tabs.workspace.selectedEntry == entry.id,
            armed: entry.open.map { tabs.isCloseArmed($0.id) } ?? false,
            name: entry.title,
            icon: entry.icon,
            saved: entry.home.contents[entry.home.focused],
            savedCommand: entry.command,
            parts: settings.tabs.bar.parts,
            layout: layout,
            button: entry.isOpen ? .unload : .delete,
            open: tabs.isLoaded(entry: entry),
            compact: true,
            marked: tabs.isMarked(.node(entry.id)),
            awake: entry.isOpen && tabs.keepsAwake(entry: entry.id) != nil,
            stopAwake: { tabs.keepAwake(entry: entry.id, until: nil) },
            renaming: tabs.renamingRow == .node(entry.id)
                ? (
                    tabs.name(of: .node(entry.id)),
                    { name in
                        if let name { tabs.rename(.node(entry.id), to: name) } else { tabs.renamingRow = nil }
                    }
                ) : nil,
            close: { entry.isOpen ? tabs.unload(entry: entry.id) : tabs.delete(entry: entry.id) }
        )
    }

    @ViewBuilder private func entryMenu(_ entry: Favorites.Entry) -> some View {
        TabLayoutMenu(tabs: tabs, row: .node(entry.id))
        SelectionMenu(tabs: tabs, row: .node(entry.id))
        KeptEntryMenu(tabs: tabs, entry: entry, animation: layout.smooth)
    }
}
