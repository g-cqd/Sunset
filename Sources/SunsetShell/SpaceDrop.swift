import SunsetPane
import SunsetRuntime
import SunsetShellModel
import SwiftUI

/// A Space's icon in `SpacesRow`: accepts either another Space's icon (reordering Spaces) or a dragged tab/entry
/// (spring-loading to switch to that Space after a short hover delay, or dropping directly to move the tab there,
/// t457).
struct SpaceDrop: DropDelegate {
    let target: SpaceModel
    @Binding var dragged: Space.ID?
    let spaces: SpacesModel
    let tabs: TabsModel
    let animation: Animation?
    let beginHover: (SpaceModel) -> Void
    let endHover: (Space.ID) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        dragged != nil || tabs.canDropDragged(ontoSpace: target)
    }

    func dropEntered(info: DropInfo) {
        if let dragged {
            withAnimation(animation) { spaces.drag(dragged, over: target.space.id) }
        } else if tabs.canDropDragged(ontoSpace: target) {
            beginHover(target)
        }
    }

    func dropExited(info: DropInfo) {
        endHover(target.space.id)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: validateDrop(info: info) ? .move : .cancel)
    }

    func performDrop(info: DropInfo) -> Bool {
        endHover(target.space.id)
        if dragged != nil {
            dragged = nil
            return Feedback.dropped(true)
        }
        return Feedback.dropped(tabs.dropDragged(ontoSpace: target))
    }
}
