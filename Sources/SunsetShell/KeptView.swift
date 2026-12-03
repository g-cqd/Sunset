package import AppKit
package import SwiftUI

/// Shows a view that its pane's content keeps (a file viewer's PDF, picture or player), so that a tab hidden and shown
/// again finds it as it left it: scrolled, zoomed or played to where it was, never made and loaded again. SwiftUI makes
/// and ends only the host (`KeptViewHost`).
package struct KeptView: NSViewRepresentable {
    package let view: NSView

    package init(_ view: NSView) {
        self.view = view
    }

    package func makeNSView(context: Context) -> KeptViewHost {
        let host = KeptViewHost(kept: view)
        host.take()
        return host
    }

    package func updateNSView(_ host: KeptViewHost, context: Context) {
        host.take()
    }

    package static func dismantleNSView(_ host: KeptViewHost, coordinator: ()) {
        host.release()
    }
}
