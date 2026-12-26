package import CoreGraphics
package import Foundation
package import WebKit

/// A page as WebKit's extensions see a tab (probed: without one, `runtime.sendMessage` from a content script finds no tab).
@MainActor package final class ExtensionTab: NSObject, WKWebExtensionTab {
    weak var page: WebContent?

    init(_ page: WebContent) {
        self.page = page
    }

    package func webView(for context: WKWebExtensionContext) -> WKWebView? {
        page?.webView
    }

    package func title(for context: WKWebExtensionContext) -> String? {
        page?.pageTitle
    }

    package func url(for context: WKWebExtensionContext) -> URL? {
        page?.url
    }

    package func pendingURL(for context: WKWebExtensionContext) -> URL? {
        guard let page, page.isLoading else { return nil }
        return page.url
    }

    /// The window it is a tab of.
    package func window(for context: WKWebExtensionContext) -> (any WKWebExtensionWindow)? {
        guard let page else { return nil }
        return ExtensionHosts.shared.window(of: page)
    }

    package func indexInWindow(for context: WKWebExtensionContext) -> Int {
        guard let page, let window = ExtensionHosts.shared.window(of: page),
            let index = window.pages().firstIndex(where: { $0 === page })
        else { return NSNotFound }
        return index
    }

    package func isSelected(for context: WKWebExtensionContext) -> Bool {
        guard let page else { return false }
        return ExtensionHosts.shared.window(of: page)?.shown() === page
    }

    package func isLoadingComplete(for context: WKWebExtensionContext) -> Bool {
        page?.isLoading == false
    }

    package func size(for context: WKWebExtensionContext) -> CGSize {
        page?.webView?.bounds.size ?? .zero
    }

    package func zoomFactor(for context: WKWebExtensionContext) -> Double {
        if let pageZoom = page?.webView?.pageZoom { return Double(pageZoom) }
        return page?.zoom ?? 1.0
    }

    package func setZoomFactor(_ zoomFactor: Double, for context: WKWebExtensionContext) async throws {
        guard let page else { return }
        page.zoom = zoomFactor
        page.webView?.pageZoom = CGFloat(zoomFactor)
    }

    package func loadURL(_ url: URL, for context: WKWebExtensionContext) async throws {
        page?.load(url)
    }

    package func reload(fromOrigin: Bool, for context: WKWebExtensionContext) async throws {
        page?.reload(fromOrigin: fromOrigin)
    }

    package func goBack(for context: WKWebExtensionContext) async throws {
        page?.goBack()
    }

    package func goForward(for context: WKWebExtensionContext) async throws {
        page?.goForward()
    }

    package func shouldGrantPermissionsOnUserGesture(for context: WKWebExtensionContext) -> Bool {
        guard let page else { return false }
        return !page.isPrivate || context.hasAccessToPrivateData
    }

    package func activate(for context: WKWebExtensionContext) async throws {
        page?.onFocusRequest()
    }

    package func close(for context: WKWebExtensionContext) async throws {
        page?.onExit()
    }
}
