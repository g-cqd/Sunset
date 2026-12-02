import Observation

/// The drag of tabs under way in the app, whichever window it started in: every window's gaps take drops while it is
/// set.
@MainActor @Observable
package final class DragUnderWay {
    package static let shared = DragUnderWay()
    package weak var origin: TabsModel?
    /// The height of the sidebar row dragged, when a row is: the gap a drop would land in opens as tall (`RowMakingRoom`).
    package var rowHeight: Double?
}
