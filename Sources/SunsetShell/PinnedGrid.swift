import AppKit
import SunsetHelp
import SunsetMetrics
import SunsetPane
import SwiftUI
import UniformTypeIdentifiers

/// The Pinned grid, at the top of the sidebar (P-b): the app's kept entries as tiles of icons, the same in every Space. A
/// click shows an entry (opening it when it is not open); everything else is in its menu. A loaded entry has a line inside
/// its tile, an unloaded one none. A tab's row dragged over the grid is given a slot, empty and unseen, where it will
/// land; dropped, it is pinned.
struct PinnedGrid: View {
    let tabs: TabsModel
    let layout: ShellSettings.Layout
    /// A drag came to the top of the list while there is no pinned entry (`TabSidebar.pinnedApproach`): the grid opens.
    var approached: Binding<Bool> = .constant(false)
    @State private var targeted = false
    /// The tile a drag is over, and how a drop on it would land (before, after, or split left/right).
    @State private var tileDrop: (owner: Favorites.NodeID, place: TabDropAction)?
    @State private var tileWidths: [Favorites.NodeID: Double] = [:]
    @Environment(\.accent) private var accent

    /// A drag under way would be pinned here.
    private var takesDrag: Bool {
        tabs.dragTargets?.pinned == true
    }

    /// Such a drag is over the grid, or came to the top of an empty one (`approached`): only then the grid opens a place
    /// for it, outlined (the owner, 2026-12-02: as a drag began, the grid grew and everything jumped).
    private var near: Bool {
        takesDrag && (targeted || tileDrop != nil || approached.wrappedValue)
    }

    var body: some View {
        let entries = tabs.pinnedEntries
        if !entries.isEmpty || near {
            PinnedTiles(gap: layout.tabSpacing) {
                ForEach(entries) { entry in
                    tile(entry)
                        .onGeometryChange(for: Double.self, of: { Double($0.size.width) }) { tileWidths[entry.id] = $0 }
                        .overlay {
                            DropVeil<RoundedRectangle>
                                .entryOverlay(
                                    id: entry.id,
                                    active: tileDrop,
                                    cornerRadius: layout.tabRadius,
                                    vertical: false,
                                    gapOffset: layout.tabSpacing / 2
                                )
                        }
                        .onDrop(
                            of: [.plainText, .utf8PlainText],
                            delegate: PinnedTileDropDelegate.make(
                                tabs: tabs,
                                entry: entry.id,
                                width: tileWidths[entry.id] ?? PinnedLayout.widths.lowerBound,
                                active: $tileDrop
                            )
                        )
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
                // The place kept for what is being dragged in ("an invisible placeholder slot"), outlined as the grid
                // is while the drag is under way.
                if near {
                    Color.clear
                        .dropTarget(shown: true, targeted: targeted, radius: layout.tabRadius)
                        .accessibilityHidden(true)
                }
            }
            .animation(layout.smooth, value: entries.map(\.id))
            .animation(layout.smooth, value: near)
            // The tiles reach the rows' edges; the grid's outline is drawn around them, past the edges, so that it does
            // not move them.
            .background {
                Color.clear
                    .padding(-Design.Space.xs)
                    .dropTarget(shown: near && !entries.isEmpty, targeted: false, radius: layout.tabRadius)
            }
            .padding(.top, Design.Space.xs)
            // The line under the grid, as under the Favorites; the rows' spacing above it.
            .padding(.bottom, layout.tabSpacing)
            .overlay(alignment: .bottom) {
                SectionSeparator(layout: layout, visible: tabs.linesShown.afterPinned && !near)
                    .offset(y: SectionSeparator.room)
            }
            .padding(.bottom, SectionSeparator.room)
            .contentShape(.rect)
            .onDrop(of: [.plainText, .utf8PlainText], isTargeted: $targeted) { _ in
                withAnimation(layout.smooth) { tabs.pinDragged() }
            }
            // The drag left the grid it came to, or ended: an empty grid closes again.
            .onChange(of: targeted) { _, now in
                if !now { approached.wrappedValue = false }
            }
            .onChange(of: takesDrag) { _, now in
                if !now { approached.wrappedValue = false }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Pinned")
        }
    }

    private func tile(_ entry: Favorites.Entry) -> some View {
        let shown = tabs.workspace.selectedEntry == entry.id
        let pane = entry.open?.focused ?? entry.home.focused
        // The corner of a tab's row: a tile is a tab, shown as its icon.
        let shape = RoundedRectangle(cornerRadius: layout.tabRadius, style: .continuous)
        // Its clicks as a row's (n7's cause: a button with a drag took the clicks before a double click was seen): a click
        // shows it, a double click of its own takes an away page back or asks its name.
        return Group {
            TabIcon(
                model: tabs.content(pane),
                icon: entry.icon,
                saved: entry.home.contents[pane],
                savedCommand: entry.command
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The shown one's accent over the tile's own fill, faded in and out (n130: it changed at once): two layers,
            // since a fill in the accent and the hierarchical one do not blend into each other.
            .background(.quaternary.opacity(shown ? 0 : 1), in: shape)
            .background(accent.color.opacity(shown ? Design.Fill.target : 0), in: shape)
            .overlay {
                // Loaded: a line inside the tile, which does not change its size; none when it is not loaded. In the
                // accent's colour for the one this window shows.
                ZStack {
                    shape.hoverHairline(layout).opacity(shown ? 0 : 1)
                    shape.focusHairline(layout, accent: accent.color).opacity(shown ? 1 : 0)
                }
                .opacity(tabs.isLoaded(entry: entry) ? 1 : 0)
            }
            .animation(layout.selection, value: shown)
            .overlay(alignment: .topTrailing) {
                // Kept awake: a cup in its corner.
                if entry.isOpen, tabs.keepsAwake(entry: entry.id) != nil {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: Design.Symbol.badge, weight: Design.Symbol.weight))
                        .foregroundStyle(.secondary)
                        .padding(Design.Space.xs)
                        .helpTopic(.keepAwake)
                        .accessibilityLabel("Keeps the Mac awake")
                }
            }
            .awayDot(tabs.isAway(entry: entry))
            .overlay {
                // Asked whether to stop what runs in it (Unload, Reset, Delete): marked as a tab's row is.
                if entry.open.map({ tabs.isCloseArmed($0.id) }) == true {
                    shape.strokeBorder(Color.red.opacity(Design.Fill.armedLine), lineWidth: 1)
                }
            }
            .contentShape(.rect)
        }
        .onTapGesture { tabs.select(entry: entry.id) }
        .simultaneousGesture(TapGesture(count: 2).onEnded { tabs.doubleClick(entry: entry.id) })
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { tabs.select(entry: entry.id) }
        .hoverPreview(tabs, entry: entry.id)
        .help(name(entry))
        .accessibilityLabel(name(entry))
        .accessibilityAddTraits(shown ? .isSelected : [])
        .inkedContextMenu { KeptEntryMenu(tabs: tabs, entry: entry, animation: layout.smooth) }
        // Dragged out: onto the Favorites it is a favourite there, onto the tabs a tab again.
        .onDrag { tabs.itemProvider(for: .entry(entry.id)) }
        .draggedAway(tabs.isDraggedAway(.node(entry.id)))
        .iconPopover(tabs: tabs, row: .node(entry.id))
        // A tile has no text to edit in place: its name is asked beside it.
        .popover(
            isPresented: Binding(
                get: { tabs.renamingRow == .node(entry.id) },
                set: { if !$0, tabs.renamingRow == .node(entry.id) { tabs.renamingRow = nil } }
            ),
            arrowEdge: .trailing
        ) { PinnedRename(tabs: tabs, entry: entry).solidPopoverBackground() }
    }

    /// What a tile is called: the name it was given, else its content's title, else what it starts from.
    private func name(_ entry: Favorites.Entry) -> String {
        let own = tabs.name(of: .node(entry.id))
        if !own.isEmpty { return own }
        return entry.home.contents[entry.home.focused].map { TabLabel.title(of: $0, command: entry.command) }
            ?? "Pinned"
    }
}
