import Foundation
import WebKit

extension ExtensionHost {
    /// Synchronizes Sunset's open windows and active tab selections with WebKit's `WKWebExtensionController`.
    /// Individual tab open/close notifications (`didOpenTab` / `didCloseTab`) are already driven directly by
    /// `WebContent.openAsExtensionTab` and `WebContent.endView`, so this only tracks window lifecycle and active
    /// tab switches (`didActivateTab`) without double-registering tabs.
    func sync(_ windows: [ExtensionWindow], focused: ExtensionWindow?) {
        let now = Dictionary(windows.map { (ObjectIdentifier($0), $0) }, uniquingKeysWith: { first, _ in first })
        for (id, window) in known where now[id] == nil {
            activeTabs[id] = nil
            controller.didCloseWindow(window)
        }
        for (id, window) in now where known[id] == nil {
            controller.didOpenWindow(window)
            activeTabs[id] = window.shown()?.extensionTab
        }
        for (id, window) in now where known[id] != nil {
            let nextActive = window.shown()?.extensionTab
            let previousActive = activeTabs[id]
            guard nextActive !== previousActive else { continue }
            if let nextActive {
                controller.didActivateTab(nextActive, previousActiveTab: previousActive)
            }
            activeTabs[id] = nextActive
        }
        known = now
        let focus = focused.flatMap { now[ObjectIdentifier($0)] }
        if focus !== front {
            controller.didFocusWindow(focus)
            front = focus
        }
    }
}
