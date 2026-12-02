import SunsetMetrics
import SunsetPane
import SwiftUI

/// The sidebar's list, and the list of the Space the window is sliding to (`SpaceSlide`). The Pinned grid slides only
/// to a Space of another profile.
extension TabSidebar {
    /// The rows: the Pinned grid, the Favorites, the tabs.
    var list: some View {
        VStack(spacing: layout.tabSpacing) {
            pinnedPart
            favoritesPart
            today
        }
    }

    /// The Pinned grid.
    var pinnedPart: some View {
        PinnedGrid(tabs: tabs, layout: layout, approached: $pinnedApproached)
            .padding(.horizontal, layout.tabSideInset)
            .frame(maxWidth: .infinity)
    }

    /// The Favorites. With nothing pinned they are the list's top, where a drag to pin comes (`pinnedApproach`).
    var favoritesPart: some View {
        FavoritesSection(tabs: tabs, settings: settings, layout: layout)
            .padding(.horizontal, layout.tabSideInset)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .top) { pinnedApproach }
    }

    /// Today's tabs.
    var today: some View {
        // Between two tabs, and at the top, a gap that takes a drop; after the last, `TodayEndDrop`, a row's room already.
        let open = openGap
        return LazyVStack(spacing: 0) {
            ForEach(Array(tabs.workspace.items.enumerated()), id: \.element.id) { index, item in
                if isPreview {
                    if index > 0 { Color.clear.frame(height: layout.tabSpacing) }
                } else {
                    // It opens into a slot instead of a line, and takes the drop over all of it, so that the rows
                    // moving do not take the drop from under the pointer.
                    GapDrop(
                        above: item.id,
                        at: index,
                        open: open,
                        place: .today(at: index),
                        tabs: tabs,
                        layout: layout,
                        gapRoom: $gapRoom
                    )
                }
                row(item)
            }
            if tabs.dragTargets != nil, !isPreview { TodayEndDrop(tabs: tabs, layout: layout) }
        }
        .animation(layout.smooth, value: open)
        .padding(.horizontal, layout.tabSideInset)
        .frame(maxWidth: .infinity)
        // A drag that ended leaves no room made: a gap or a row it was over may have gone without being told.
        .onChange(of: tabs.dragTargets == nil) { _, ended in
            if ended {
                gapRoom = nil
                rowDrop = nil
            }
        }
    }

    /// The list of the Space the window is sliding to, beside this one's: a column of its own from the top, so that its
    /// tabs follow its own Pinned grid and Favorites, where they will be once the slide has ended. A part both Spaces
    /// show keeps its place, empty: this list draws it, still.
    @ViewBuilder var besideColumn: some View {
        if let beside = tabs.slide.beside {
            let other = preview(beside.tabs)
            VStack(spacing: layout.tabSpacing) {
                ForEach(beside.column, id: \.self) { part in
                    switch part {
                        case .kept(.pinned): Color.clear.frame(height: keptHeights.pinned)
                        case .kept(.favorites): Color.clear.frame(height: keptHeights.favorites)
                        case .own(.pinned): other.pinnedPart
                        case .own(.favorites): other.favoritesPart
                        case .own(.today), .kept(.today): other.today
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            // Faded above the app's bar as this list's tabs are.
            .mask { fade(scrolled: 0) }
            .offset(x: tabs.slide.shift + (beside.isNext ? tabs.slide.width : -tabs.slide.width))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// This sidebar's list for another window's model: the rows alone.
    private func preview(_ model: TabsModel) -> TabSidebar {
        var other = self
        other.tabs = model
        other.isPreview = true
        return other
    }
}
