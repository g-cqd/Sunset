import SunsetPane
import SunsetRuntime
import SunsetShellModel
import SwiftUI
import UniformTypeIdentifiers

/// Invisible edge strips on the leading and trailing sides of the sidebar while a tab drag is under way: holding the
/// drag over either edge for `Design.Motion.spaceDragDwell` slides to the adjacent Space in that direction so the user
/// can place the dragged tab anywhere in the destination Space (t457).
struct SpaceDragEdges: View {
    @Environment(\.runtime) private var runtime

    let tabs: TabsModel
    @State private var hoveredDirection: Int?
    @State private var dwellTask: Task<Void, Never>?

    var body: some View {
        if tabs.dragTargets != nil {
            HStack(spacing: 0) {
                edge(direction: -1)
                Spacer(minLength: 0)
                edge(direction: 1)
            }
            .onDisappear { cancelDwell() }
            .onChange(of: tabs.dragTargets == nil) { _, ended in
                if ended { cancelDwell() }
            }
        }
    }

    @ViewBuilder private func edge(direction: Int) -> some View {
        let active = tabs.neighbourSpace(in: direction) != nil
        if active {
            let hovered = hoveredDirection == direction
            Color.clear
                .frame(width: Design.Motion.spaceDragEdge)
                .frame(maxHeight: .infinity)
                .overlay {
                    // Subtle vertical pill hinting that holding here will slide to the adjacent Space.
                    Capsule()
                        .fill(.primary.opacity(hovered ? Design.Fill.selected : 0))
                        .frame(width: Design.Space.xs, height: Design.Size.fieldLarge)
                        .animation(.smooth, value: hovered)
                }
                .contentShape(.rect)
                .onDrop(
                    of: [.plainText, .utf8PlainText],
                    delegate: EdgeDrop(
                        direction: direction,
                        tabs: tabs,
                        enter: { beginDwell(direction) },
                        exit: { endDwell(direction) }
                    )
                )
                .accessibilityHidden(true)
        }
    }

    private func beginDwell(_ direction: Int) {
        guard hoveredDirection != direction else { return }
        cancelDwell()
        hoveredDirection = direction
        dwellTask = runtime.task(role: .observation) { @MainActor in
            await runtime.sleep(for: Design.Motion.spaceDragDwell)
            while !Task.isCancelled, hoveredDirection == direction, tabs.dragTargets != nil {
                guard tabs.stepSpaceForDrag(in: direction) else { break }
                // Wait for the slide plus a repeat dwell so holding at the edge can cross multiple Spaces smoothly.
                await runtime.sleep(for: Design.Motion.spaceDragRepeat)
            }
        }
    }

    private func endDwell(_ direction: Int) {
        guard hoveredDirection == direction else { return }
        cancelDwell()
    }

    private func cancelDwell() {
        dwellTask?.cancel()
        dwellTask = nil
        hoveredDirection = nil
    }

    private struct EdgeDrop: DropDelegate {
        let direction: Int
        let tabs: TabsModel
        let enter: () -> Void
        let exit: () -> Void

        func validateDrop(info: DropInfo) -> Bool {
            tabs.neighbourSpace(in: direction) != nil && tabs.dragTargets != nil
        }

        func dropEntered(info: DropInfo) {
            enter()
        }

        func dropExited(info: DropInfo) {
            exit()
        }

        func dropUpdated(info: DropInfo) -> DropProposal? {
            DropProposal(operation: validateDrop(info: info) ? .move : .cancel)
        }

        func performDrop(info: DropInfo) -> Bool {
            exit()
            // Letting go right on the edge while a neighbour exists moves the tab into that Space directly.
            guard let target = tabs.neighbourSpace(in: direction) else { return false }
            return Feedback.dropped(tabs.dropDragged(ontoSpace: target))
        }
    }
}
