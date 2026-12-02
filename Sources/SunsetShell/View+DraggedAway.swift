import SunsetShellModel
import SwiftUI

extension View {
    /// A row being dragged (`TabsModel.isDraggedAway`): its place stays, empty, until the drop.
    func draggedAway(_ away: Bool) -> some View {
        opacity(away ? Design.Fill.draggedAway : 1)
    }
}
