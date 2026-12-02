import SunsetMetrics
import SwiftUI
import UniformTypeIdentifiers

/// The gap between two rows of the sidebar as a place to drop: "the spacing between tabs […] might be one interactive
/// target for dropping that only highlights when hovered during drag and drop". It is as tall as the rows' spacing
/// (nothing at the ends of a section), and takes a drop over a band reaching a quarter into the rows beside it; a line in
/// its middle shows only while a drop it would take is over it.
struct GapDrop: View {
    let tabs: TabsModel
    let layout: ShellSettings.Layout
    let place: SectionDrop
    /// As tall as the rows' spacing between two rows; nothing at a section's top or bottom.
    var between = true
    /// Its line shows while a drop it would take is over it; off where the rows make room instead.
    var line = true
    /// Opened by this much where a drop would land (`RowMakingRoom`): a slot for the dragged row, the rows below moved down.
    var opened: Double = 0
    /// Told when a drop it would take comes over it and leaves.
    var onTargeted: (Bool) -> Void = { _ in }
    @State private var targeted = false

    var body: some View {
        let height = (between ? layout.tabSpacing : 0) + opened
        Color.clear
            .frame(height: height)
            .overlay {
                Color.clear
                    .frame(height: height + 2 * layout.dropReach)
                    .contentShape(.rect)
                    .overlay {
                        if targeted, line {
                            Capsule().fill(DropVeil<Rectangle>.line).frame(height: Design.Space.hair)
                                .padding(.horizontal, Design.Space.xs)
                                .transition(.opacity)
                        }
                    }
                    .onDrop(
                        of: [.plainText, .utf8PlainText],
                        delegate: Delegate(tabs: tabs, place: place, targeted: $targeted)
                    )
                    // Only while tabs are dragged: else the rows' edges are the rows' (clicks, hover).
                    .allowsHitTesting(DragUnderWay.shared.origin != nil)
            }
            .zIndex(1)
            .animation(layout.smooth, value: targeted)
            .onChange(of: targeted) { _, now in onTargeted(now) }
            .accessibilityHidden(true)
    }

    private struct Delegate: DropDelegate {
        let tabs: TabsModel
        let place: SectionDrop
        @Binding var targeted: Bool

        func validateDrop(info: DropInfo) -> Bool {
            tabs.canDropDragged(in: place)
        }
        func dropEntered(info: DropInfo) {
            targeted = validateDrop(info: info)
        }
        func dropUpdated(info: DropInfo) -> DropProposal? {
            DropProposal(operation: targeted ? .move : .cancel)
        }
        func dropExited(info: DropInfo) {
            targeted = false
        }

        func performDrop(info: DropInfo) -> Bool {
            targeted = false
            return Feedback.dropped(tabs.dropDragged(in: place))
        }
    }
}

extension ShellSettings.Layout {
    /// How far a row's drop line reaches past its edge, to sit in the middle of the gap beside it.
    var gapMarkOutset: Double {
        (tabSpacing + Design.Space.hair) / 2
    }

    /// How far past its edges a place to drop takes a drop: a quarter of a row.
    var dropReach: Double {
        Design.oneLineHeight(self, height: Design.Size.tabRow) / 4
    }

    /// How much a gap opens where a dragged tab would land: the dragged row's height and one spacing, a slot as the rows
    /// have (the owner, 2026-12-02: half a tab was not enough).
    @MainActor var openedGap: Double {
        (DragUnderWay.shared.rowHeight ?? Design.oneLineHeight(self, height: Design.Size.tabRow)) + tabSpacing
    }
}
