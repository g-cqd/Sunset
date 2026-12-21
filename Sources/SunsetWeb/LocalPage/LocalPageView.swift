package import AppKit
package import Foundation
internal import SunsetRuntime
package import SwiftUI
internal import WebKit

/// A page document (HTML, XHTML, SVG) drawn as a page: the editor's text in a web view of its own, drawn again as it
/// changes, where it was scrolled to. The page reads only its file's folder (its styles, scripts and pictures), keeps no
/// website data, has no extension or password filling, and reaches the network only when `allowsNetwork`. One more
/// `folderChanges` (a style saved elsewhere) draws it again. A link it follows goes to `onLink`.
///
/// When `session` is supplied, its `WKWebView` is parked via `WebViewParking` on view teardown and re-attached without
/// reloading when the tab or Space is shown again.
package struct LocalPageView: NSViewRepresentable {
    package let text: String
    /// The file, whose folder the page may read; nil for a document of the store.
    package let file: URL?
    package let allowsNetwork: Bool
    package let folderChanges: Int
    package let session: LocalPageSession?
    package let onLink: @MainActor (URL) -> Void

    package init(
        text: String,
        file: URL?,
        allowsNetwork: Bool,
        folderChanges: Int = 0,
        session: LocalPageSession? = nil,
        onLink: @escaping @MainActor (URL) -> Void
    ) {
        self.text = text
        self.file = file
        self.allowsNetwork = allowsNetwork
        self.folderChanges = folderChanges
        self.session = session
        self.onLink = onLink
    }

    @MainActor package final class Coordinator {
        var ownedSession: LocalPageSession?
        let isPersistent: Bool

        init(session: LocalPageSession?, onLink: @escaping @MainActor (URL) -> Void) {
            if let session {
                self.ownedSession = session
                self.isPersistent = true
            } else {
                self.ownedSession = LocalPageSession(onLink: onLink)
                self.isPersistent = false
            }
        }
    }

    package func makeCoordinator() -> Coordinator {
        Coordinator(session: session, onLink: onLink)
    }

    package func makeNSView(context: Context) -> NSView {
        guard let active = session ?? context.coordinator.ownedSession else { return NSView() }
        let host = WebViewHostView(webView: active.webView)
        active.show(
            text: text,
            file: file,
            allowsNetwork: allowsNetwork,
            folderChanges: folderChanges,
            colorScheme: context.environment.colorScheme,
            onLink: onLink
        )
        host.place()
        return host
    }

    package func updateNSView(_ view: NSView, context: Context) {
        guard let host = view as? WebViewHostView,
            let active = session ?? context.coordinator.ownedSession
        else { return }
        active.show(
            text: text,
            file: file,
            allowsNetwork: allowsNetwork,
            folderChanges: folderChanges,
            colorScheme: context.environment.colorScheme,
            onLink: onLink
        )
        host.place()
    }

    package static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        if coordinator.isPersistent {
            // Keep the local HTML/SVG page alive across tab and Space switches without reloading.
            if let host = view as? WebViewHostView {
                WebViewParking.park(host.webView, from: host)
            }
        } else {
            coordinator.ownedSession?.stop()
            coordinator.ownedSession = nil
        }
    }
}
