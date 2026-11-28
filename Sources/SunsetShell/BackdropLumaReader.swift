import AemiSDR
import SwiftUI

/// The reader itself, in SwiftUI: the level it last saw.
struct BackdropLumaReader: NSViewRepresentable {
    @Binding var level: LumaLevel?

    func makeNSView(context: Context) -> BackdropLumaView {
        let view = BackdropLumaView()
        view.boundaries = BackdropInk.boundaries
        view.onLevel = { level in
            // Reported outside SwiftUI's update.
            self.level = level
        }
        return view
    }

    func updateNSView(_ view: BackdropLumaView, context: Context) {}
}
