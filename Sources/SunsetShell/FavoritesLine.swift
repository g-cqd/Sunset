import SunsetMetrics
import SwiftUI
import UniformTypeIdentifiers

/// The thin line between the Favorites and the tabs. A tab dropped on it is kept at the end of the Favorites. While a drag that it would take
/// is under way, it takes it over a band reaching a quarter of a row above it; only when the drag comes into that band does it open into a
/// place to drop, outlined and said ("Keep in Favorites"): a drag that begins moves nothing (the owner, 2026-12-02: "everything jumps").
struct FavoritesLine: View {
    let tabs: TabsModel
    let layout: ShellSettings.Layout
    let visible: Bool
    @State private var targeted = false

    /// A drag under way would be kept in the Favorites: the line opens into a place to drop it, said in words.
    private var takesDrag: Bool {
        tabs.dragTargets?.favorites == true
    }

    var body: some View {
        Group {
            if takesDrag, targeted {
                Label("Keep in Favorites", systemImage: "star")
                    .font(Design.Text.detail)
                    .foregroundStyle(targeted ? .primary : .secondary)
                    .frame(maxWidth: .infinity)
                    // As tall as a tab's row: a row's padding around a line of text.
                    .padding(.vertical, layout.tabPaddingVertical + Design.Space.s)
                    .dropTarget(shown: true, targeted: targeted, radius: layout.tabRadius)
                    .padding(.vertical, Design.Space.xs)
                    .transition(.opacity)
            } else {
                SectionSeparator(layout: layout, visible: visible, collapsed: !visible && !tabs.pinnedEntries.isEmpty)
            }
        }
        .overlay {
            // The band that takes the drop: the line or the place it opened into, and a quarter of a row above, so that
            // it stays under the pointer as it opens.
            Color.clear
                .padding(.top, -layout.dropReach)
                .contentShape(.rect)
                .onDrop(
                    of: [.plainText, .utf8PlainText],
                    delegate: TargetDrop(
                        targeted: $targeted,
                        allows: { tabs.canDropOnFavoritesLine },
                        drop: { tabs.dropDraggedOnFavoritesLine() }
                    )
                )
                .allowsHitTesting(takesDrag)
        }
        .zIndex(1)
        .animation(layout.smooth, value: targeted)
    }
}
