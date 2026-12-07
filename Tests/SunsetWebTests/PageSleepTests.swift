import AemiTestKit
import AppKit
import Foundation
import SunsetPane
import Testing
import WebKit

@testable import SunsetWeb
@testable import SunsetWebModel

/// Pages not on screen are unloaded after `web.unloadAfter` hours, and under memory pressure the longest idle first;
/// never one that plays, captures, is kept awake or is in the Pinned grid.
@MainActor @Suite("Pages put to sleep", .timeLimit(.minutes(1 * SanitizerScale.factor)))
struct PageSleepTests {
    private let settings = WebSettings(applicationName: "Version/26.0 Safari/605.1.15")

    @Test func `pages hidden longer than the delay go; under pressure the longest idle goes first; exempt ones never`()
    {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_000)
        func hidden(_ hours: Double, exempt: Bool = false) -> PageSleep.Candidate {
            PageSleep.Candidate(hiddenSince: now.addingTimeInterval(-hours * 3600), exempt: exempt)
        }
        let pages = [
            hidden(13), hidden(2), hidden(30, exempt: true), PageSleep.Candidate(hiddenSince: nil, exempt: false)
        ]
        #expect(PageSleep.choose(pages, now: now, unloadAfter: 12, pressure: false) == [0])
        #expect(PageSleep.choose(pages, now: now, unloadAfter: 0, pressure: false).isEmpty, "0: never by the delay")
        #expect(
            PageSleep.choose(pages, now: now, unloadAfter: 0, pressure: true) == [0],
            "the longest idle, one at a time"
        )
        #expect(PageSleep.choose([hidden(1), hidden(5)], now: now, unloadAfter: 12, pressure: true) == [1])
        #expect(
            PageSleep.choose([hidden(1)], now: now, unloadAfter: 12, pressure: true, unloadsUnderPressure: false)
                .isEmpty
        )
    }

    @Test func `a page unloaded lets its view go, keeps its address and history, and comes back when shown`()
        async throws
    {
        let page = WebContent(url: nil, settings: settings)
        page.setState(focused: true, visible: true)
        let view = try #require(page.webView)
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 320, height: 200),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.loadHTMLString("<title>Kept</title><body>kept</body>", baseURL: URL(string: "https://example.org/a"))
        try await waitForObservedState { page.title == "Kept" }
        page.setState(focused: false, visible: false)
        #expect(page.unload())
        #expect(page.webView == nil && page.isUnloaded && page.descriptor.state["history"] != nil)
        #expect(page.title == "Kept", "its row keeps its name")
        page.setState(focused: true, visible: true)
        #expect(page.webView != nil && !page.isUnloaded)
        page.setState(focused: false, visible: true)
        #expect(!page.unload(), "a page on screen is not unloaded")
        window.close()
        page.stop()
    }

    /// Load indicators did not follow a page's end. A page let go of while it loads no longer loads: nothing is left
    /// saying it does (its ring, the Stop item, the window bar's stop button). This Mac read macOS's warning level (2)
    /// for minutes on end with 48 % of its memory free, and a page was unloaded every minute of it. Only the critical
    /// level (4) is memory short.
    @Test func `memory is short at macOS's critical level only, not at its warning`() {
        #expect(!PageSleep.memoryIsShort(level: 1))
        #expect(!PageSleep.memoryIsShort(level: 2), "warning: the system compresses, nothing is short yet")
        #expect(PageSleep.memoryIsShort(level: 4))
    }

    /// A page back from the session is not loaded until it is shown; its icon says so, as an unloaded page's does.
    /// Pointed at, its preview shows and it stays unloaded (n160: the preview loaded the page).
    @Test func `a page back from the session is unloaded until it is shown, not when it is pointed at`() {
        let saved = PaneDescriptor(kind: WebContent.kind, state: ["url": "https://example.org/", "title": "Example"])
        let page = WebContent(descriptor: saved, settings: settings)
        #expect(page.isUnloaded && page.webView == nil)
        page.prepare()
        #expect(page.isUnloaded && page.webView == nil, "pointed at, it stays unloaded")
        page.setState(focused: false, visible: true)
        #expect(!page.isUnloaded && page.webView != nil)
        page.stop()
    }

    /// n160: a page unloaded while hidden stays so when its row is pointed at; a page made and never shown gets ready.
    @Test func `pointed at, an unloaded page stays unloaded and a page never shown starts loading`() {
        let unloaded = WebContent(url: nil, settings: settings)
        unloaded.setState(focused: false, visible: true)
        unloaded.setState(focused: false, visible: false)
        #expect(unloaded.unload())
        unloaded.prepare()
        #expect(unloaded.isUnloaded && unloaded.webView == nil)
        unloaded.stop()

        let fresh = WebContent(url: nil, settings: settings)
        #expect(!fresh.isUnloaded && fresh.webView == nil)
        fresh.prepare()
        #expect(fresh.webView != nil)
        fresh.stop()
    }

    @Test func `a page unloaded while it loads is said to load no more`() async throws {
        let page = WebContent(url: nil, settings: settings)
        page.setState(focused: true, visible: true)
        // An address nothing answers: it loads until it is stopped.
        page.load(try #require(URL(string: "http://10.255.255.1/")))
        try await waitForObservedState { page.isLoading }
        page.setState(focused: false, visible: false)
        #expect(page.unload())
        #expect(!page.isLoading && page.progress == nil)
        page.stop()
    }
}
