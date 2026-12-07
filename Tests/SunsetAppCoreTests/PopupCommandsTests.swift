import AppKit
import SunsetShellModel
import SunsetWeb
import SunsetWebModel
import Testing

@testable import SunsetApp

/// A pop-up or a peek has the keyboard: the page's commands act on its page (⌘L its address bar) and ⌘W closes it, not the
/// window of tabs behind it. Both did nothing there, or acted on the window behind (the owner, 2026-12-07).
@MainActor @Suite("Commands in a pop-up or a peek")
struct PopupCommandsTests {
    private static func peek() -> (PopupWindowStore, PopupWindowStore.Popup, NSWindow) {
        let store = PopupWindowStore()
        let page = WebContent(url: nil, settings: WebSettings(applicationName: "Version/26.0 Safari/605.1.15"))
        let popup = PopupWindowStore.Popup(page: page, openerSpace: nil, kind: .peek)
        let window = NSWindow(contentRect: .zero, styleMask: .titled, backing: .buffered, defer: true)
        popup.window = window
        store.insert(popup, id: UUID())
        return (store, popup, window)
    }

    @Test func `the page of a peek with the keyboard is what the page's commands act on`() {
        let (store, popup, window) = Self.peek()
        defer { popup.page.stop() }
        let target = AppCommandRunner.Target.acting(key: window, popups: store)
        #expect(target.page === popup.page)
        #expect(AppCommandRunner.isEnabled(.openAddress, on: target))
        AppCommandRunner.run(.openAddress, on: target)
        #expect(popup.page.wantsAddress, "⌘L: its address bar takes the keyboard")
    }

    @Test func `⌘W closes the peek's window, and only when it has the keyboard`() {
        let (store, popup, window) = Self.peek()
        defer { popup.page.stop() }
        #expect(AppActions.keyPopupWindow(key: window, popups: store) === window)
        let other = NSWindow(contentRect: .zero, styleMask: .titled, backing: .buffered, defer: true)
        #expect(AppActions.keyPopupWindow(key: other, popups: store) == nil)
        #expect(AppActions.keyPopupWindow(key: nil, popups: store) == nil)
    }
}
