import SunsetMetrics
import SwiftUI
import UniformTypeIdentifiers

extension TabSidebar {
    /// With nothing pinned, a drag that could be pinned opens the Pinned grid when it comes to the top of the list: a
    /// band a quarter of a row tall, unseen, over the first row's top. The grid is not opened as the drag begins, which
    /// moved every row (the owner, 2026-12-02: "everything jumps").
    @ViewBuilder var pinnedApproach: some View {
        if tabs.dragTargets?.pinned == true, tabs.pinnedEntries.isEmpty, !pinnedApproached {
            Color.clear
                .frame(height: layout.dropReach)
                .contentShape(.rect)
                .onDrop(of: [.plainText, .utf8PlainText], isTargeted: $pinnedApproached) { _ in
                    withAnimation(layout.smooth) { tabs.pinDragged() }
                }
                .accessibilityHidden(true)
        }
    }
}
