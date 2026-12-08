import AemiTestKit
import AppKit
import SunsetPrivate
import SunsetTestSupport
import SwiftUI
import Testing
import WebKit

@testable import SunsetWeb
@testable import SunsetWebModel

/// The Web Inspector flickered and showed nothing; it works in every kind of split and detached. Docked, WebKit puts the inspector beside the page in the page's superview
/// (Sunset's `WebViewHostView`) and gives the page what is left; the host set the page back to its whole size at every layout, over the inspector: the two fought
/// (flicker), the inspector under the page (nothing shown).
@MainActor @Suite("The web inspector, docked in a pane", .serialized, .timeLimit(.minutes(1 * SanitizerScale.factor)))
struct InspectorDockingTests {
    private func hosted() async throws -> (NSWindow, WebViewHostView, WebContent) {
        var settings = WebSettings(applicationName: "x")
        settings.developer = true
        let page = WebContent(url: nil, settings: settings)
        page.setState(focused: false, visible: true)
        let view = try #require(page.webView)
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 900, height: 700),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let host = WebViewHostView(webView: view)
        window.contentView = host
        host.frame = window.contentView?.bounds ?? .zero
        host.place()
        window.makeKeyAndOrderFront(nil)
        view.loadHTMLString("<p>inspect me</p>", baseURL: URL(string: "https://inspect.example/"))
        try await waitForObservedState { !page.isLoading && page.webView?.url?.host() == "inspect.example" }
        return (window, host, page)
    }

    /// The inspector's view: the host's subview that is not the page's.
    private func inspectorView(in host: WebViewHostView) -> NSView? {
        host.subviews.first { $0 !== host.webView }
    }

    @Test func `docked: the inspector is beside the page, both stay put, and a resize keeps them apart`() async throws {
        let (window, host, page) = try await hosted()
        defer {
            page.closeInspector()
            window.close()
            page.stop()
        }
        await page.showInspector(docked: true)
        // WebKit's state, with no event to wait for: looked at until it holds.
        #expect(await RealWait.until { (self.inspectorView(in: host)?.frame.height ?? 0) > 50 })
        let inspector = try #require(inspectorView(in: host), "no inspector beside the page")
        let pageFrame = host.webView.frame
        #expect(inspector.frame.height > 50 && inspector.frame.width > 50, "inspector \(inspector.frame)")
        #expect(!pageFrame.intersects(inspector.frame), "page \(pageFrame) over inspector \(inspector.frame)")
        // Stays put: layouts do not move the page back over it (the flicker).
        for _ in 0 ..< 5 {
            host.needsLayout = true
            host.layoutSubtreeIfNeeded()
        }
        #expect(host.webView.frame == pageFrame, "moved to \(host.webView.frame)")
        // A pane resized (a split dragged): both follow, still apart, filling the pane.
        window.setContentSize(CGSize(width: 700, height: 600))
        host.layoutSubtreeIfNeeded()
        await RealWait.until { abs(host.webView.frame.union(inspector.frame).height - host.bounds.height) < 1.5 }
        #expect(!host.webView.frame.intersects(inspector.frame), "page \(host.webView.frame) over \(inspector.frame)")
        #expect(abs(host.webView.frame.union(inspector.frame).width - host.bounds.width) < 1.5)
        #expect(abs(host.webView.frame.union(inspector.frame).height - host.bounds.height) < 1.5)
    }

    /// A page moved to another pane (a tab shown elsewhere, the split changed, a tab put in its own window): the docked
    /// inspector goes with it, and the pane it left keeps nothing of it.
    @Test func `docked, the page moved to another pane or window takes its inspector along`() async throws {
        let (window, host, page) = try await hosted()
        let other = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 800, height: 600),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        other.isReleasedWhenClosed = false
        defer {
            page.closeInspector()
            window.close()
            other.close()
            page.stop()
        }
        await page.showInspector(docked: true)
        #expect(await RealWait.until { host.isInspectorDocked })
        let moved = WebViewHostView(webView: host.webView)
        other.contentView = moved
        moved.frame = other.contentView?.bounds ?? .zero
        moved.place()
        other.makeKeyAndOrderFront(nil)
        moved.layoutSubtreeIfNeeded()
        await RealWait.until { (moved.subviews.first { $0 !== moved.webView }?.frame.height ?? 0) > 50 }
        #expect(!host.isInspectorDocked && host.subviews.isEmpty, "the old pane keeps \(host.subviews)")
        let inspector = try #require(moved.subviews.first { $0 !== moved.webView }, "no inspector in the new pane")
        #expect(!moved.webView.frame.intersects(inspector.frame) && inspector.frame.height > 50)
        #expect(abs(moved.webView.frame.union(inspector.frame).height - moved.bounds.height) < 1.5)
    }

    @Test(.macOS27)
    func `closed, the page has its whole pane back; detached, the inspector is in a window and the page whole`()
        async throws
    {
        let (window, host, page) = try await hosted()
        defer {
            page.closeInspector()
            window.close()
            page.stop()
        }
        await page.showInspector(docked: true)
        #expect(await RealWait.until { host.isInspectorDocked })
        page.closeInspector()
        #expect(await RealWait.until { !host.isInspectorDocked })
        host.layoutSubtreeIfNeeded()
        #expect(
            host.webView.frame == host.bounds && !host.isInspectorDocked,
            "closed: page \(host.webView.frame) in \(host.bounds), \(host.subviews.map { "\(type(of: $0)) \($0.frame) hidden \($0.isHidden)" })"
        )
        await page.showInspector(docked: false)
        await RealWait.until { NSApp.windows.contains { $0 !== window && $0.isVisible && $0.frame.width > 200 } }
        host.layoutSubtreeIfNeeded()
        #expect(page.isInspectorVisible)
        #expect(host.webView.frame == host.bounds && !host.isInspectorDocked)
        let windows = NSApp.windows.filter { $0 !== window && $0.isVisible && $0.contentView?.frame.width ?? 0 > 200 }
        #expect(
            !windows.isEmpty,
            "no inspector window: \(NSApp.windows.map { "\(type(of: $0)) visible \($0.isVisible) \($0.frame)" })"
        )
    }

    /// The owner (2026-11-23, t339), seen live: a tab hidden and shown again lost its docked inspector, and its page kept
    /// the inspector's room as a dark band. Hidden, its pane goes, and the host is freed with it; shown, a new host takes
    /// the page.
    @Test func `docked, the page hidden and shown again in a new pane keeps its inspector and its whole room`()
        async throws
    {
        var settings = WebSettings(applicationName: "x")
        settings.developer = true
        let page = WebContent(url: nil, settings: settings)
        page.setState(focused: false, visible: true)
        let view = try #require(page.webView)
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 900, height: 700),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        defer {
            page.closeInspector()
            window.close()
            page.stop()
        }
        weak var old: WebViewHostView?
        do {
            let host = WebViewHostView(webView: view)
            old = host
            window.contentView = host
            host.frame = window.contentView?.bounds ?? .zero
            host.place()
            window.makeKeyAndOrderFront(nil)
            view.loadHTMLString("<p>inspect me</p>", baseURL: URL(string: "https://inspect.example/"))
            try await waitForObservedState { !page.isLoading && page.webView?.url?.host() == "inspect.example" }
            await page.showInspector(docked: true)
            #expect(await RealWait.until { host.isInspectorDocked })
            // Hidden: the pane, and the host, go (as SwiftUI dismantles them).
            window.contentView = NSView()
            WebViewHost.dismantleNSView(host, coordinator: ())
        }
        #expect(await RealWait.until { old == nil }, "the old host is freed, as in the app")
        // Shown again: a new host for the page.
        let shown = WebViewHostView(webView: view)
        window.contentView = shown
        shown.frame = window.contentView?.bounds ?? .zero
        shown.place()
        shown.layoutSubtreeIfNeeded()
        await RealWait.until { (shown.subviews.first { $0 !== shown.webView }?.frame.height ?? 0) > 50 }
        let inspector = try #require(shown.subviews.first { $0 !== shown.webView }, "the inspector did not come back")
        #expect(!shown.webView.frame.intersects(inspector.frame) && inspector.frame.height > 50)
        #expect(abs(shown.webView.frame.union(inspector.frame).height - shown.bounds.height) < 1.5, "no band left")
    }

    /// Seen live (2026-12-08): swiping to another Space and back, the tab that had its inspector docked came back without it.
    /// Hidden in the Space left, the page was among those page sleep unloads (under memory pressure, the one hidden the
    /// longest goes first), and made again it had no inspector. An open inspector keeps its page loaded.
    @Test func `docked, the page hidden in a Space left is not unloaded, and shown again has its inspector`()
        async throws
    {
        let (window, host, page) = try await hosted()
        defer {
            page.closeInspector()
            window.close()
            page.stop()
        }
        await page.showInspector(docked: true)
        #expect(await RealWait.until { host.isInspectorDocked })
        // Another Space shown: the tab's pane goes, and the page is hidden.
        window.contentView = NSView()
        WebViewHost.dismantleNSView(host, coordinator: ())
        page.setState(focused: false, visible: false)
        #expect(page.mustStayLoaded)
        #expect(!page.unload(), "the page with its inspector open was unloaded")
        // Back to the Space: a new pane for the page, with its inspector.
        let view = try #require(page.webView)
        page.setState(focused: false, visible: true)
        let shown = WebViewHostView(webView: view)
        window.contentView = shown
        shown.frame = window.contentView?.bounds ?? .zero
        shown.place()
        shown.layoutSubtreeIfNeeded()
        #expect(await RealWait.until { (shown.subviews.first { $0 !== shown.webView }?.frame.height ?? 0) > 50 })
        #expect(page.isInspectorVisible)
    }
}
