internal import AppKit
package import Foundation
internal import SunsetRuntime
package import SwiftUI
package import WebKit

/// Persistent WebKit host for a local page document (HTML, XHTML, SVG): outlives SwiftUI view teardown when
/// the user switches to another tab or Space, parking its `WKWebView` via `WebViewParking` instead of destroying
/// and reloading the page on every focus change. Torn down only when `stop()` is called (tab closed).
@MainActor package final class LocalPageSession {
    package let webView: WKWebView
    package let loader: LocalPageLoader
    /// Monotonic counter incremented when the file's parent folder changes on disk; kept on the session so
    /// switching tabs/Spaces does not reset it to `0` and trigger a spurious reload.
    package var folderChanges = 0
    private var stopped = false

    package init(onLink: @escaping @MainActor (URL) -> Void) {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let loader = LocalPageLoader(onLink: onLink)
        LocalPageLinks.install(in: configuration.userContentController) { [weak loader] in loader?.onLink($0) }
        let view = WKWebView(frame: .zero, configuration: configuration)
        TestProcessPools.keep(view)
        view.navigationDelegate = loader
        loader.view = view
        self.webView = view
        self.loader = loader
    }

    package func show(
        text: String,
        file: URL?,
        allowsNetwork: Bool,
        folderChanges: Int,
        colorScheme: ColorScheme,
        onLink: @escaping @MainActor (URL) -> Void
    ) {
        guard !stopped else { return }
        webView.appearance = NSAppearance(named: colorScheme == .dark ? .darkAqua : .aqua)
        loader.onLink = onLink
        loader.show(
            LocalPageLoader.Wanted(
                text: text,
                file: file,
                allowsNetwork: allowsNetwork,
                folderChanges: folderChanges
            )
        )
    }

    package func stop() {
        guard !stopped else { return }
        stopped = true
        LocalPageLinks.remove(from: webView.configuration.userContentController)
        loader.stop()
        WebViewParking.release(webView)
    }
}
