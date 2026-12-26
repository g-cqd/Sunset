import Foundation
import WebKit

extension ExtensionHost {
    /// Synchronizes Sunset's open windows, tabs, and active tab selections with WebKit's `WKWebExtensionController`,
    /// firing `didOpenTab`, `didCloseTab`, and `didActivateTab` on already-open windows so extensions such as
    /// SafeInCloud receive `chrome.tabs.onActivated` / `chrome.tabs.onRemoved` events cleanly.
    func sync(_ windows: [ExtensionWindow], focused: ExtensionWindow?) {
        let now = Dictionary(windows.map { (ObjectIdentifier($0), $0) }, uniquingKeysWith: { first, _ in first })
        let currentTabs = Self.collectTabs(in: windows)
        notifyTabClosures(previous: knownTabs, current: currentTabs, openWindows: now)
        notifyWindowLifecycle(previous: known, current: now)
        notifyTabChanges(previous: knownTabs, current: currentTabs, openWindows: now)
        known = now
        knownTabs = currentTabs
        let focus = focused.flatMap { now[ObjectIdentifier($0)] }
        if focus !== front {
            controller.didFocusWindow(focus)
            front = focus
        }
    }

    private static func collectTabs(
        in windows: [ExtensionWindow]
    ) -> [ObjectIdentifier: (tab: ExtensionTab, windowID: ObjectIdentifier)] {
        var result: [ObjectIdentifier: (tab: ExtensionTab, windowID: ObjectIdentifier)] = [:]
        for window in windows {
            let windowID = ObjectIdentifier(window)
            for page in window.pages() {
                if let tab = page.extensionTab {
                    result[ObjectIdentifier(tab)] = (tab, windowID)
                }
            }
        }
        return result
    }

    private func notifyTabClosures(
        previous: [ObjectIdentifier: (tab: ExtensionTab, windowID: ObjectIdentifier)],
        current: [ObjectIdentifier: (tab: ExtensionTab, windowID: ObjectIdentifier)],
        openWindows: [ObjectIdentifier: ExtensionWindow]
    ) {
        for (id, entry) in previous where current[id] == nil && openWindows[entry.windowID] != nil {
            controller.didCloseTab(entry.tab, windowIsClosing: false)
        }
    }

    private func notifyWindowLifecycle(
        previous: [ObjectIdentifier: ExtensionWindow],
        current: [ObjectIdentifier: ExtensionWindow]
    ) {
        for (id, window) in previous where current[id] == nil {
            activeTabs[id] = nil
            controller.didCloseWindow(window)
        }
        for (id, window) in current where previous[id] == nil {
            controller.didOpenWindow(window)
            activeTabs[id] = window.shown()?.extensionTab
        }
    }

    private func notifyTabChanges(
        previous: [ObjectIdentifier: (tab: ExtensionTab, windowID: ObjectIdentifier)],
        current: [ObjectIdentifier: (tab: ExtensionTab, windowID: ObjectIdentifier)],
        openWindows: [ObjectIdentifier: ExtensionWindow]
    ) {
        for (id, entry) in current where previous[id] == nil && known[entry.windowID] != nil {
            controller.didOpenTab(entry.tab)
        }
        for (id, window) in openWindows where known[id] != nil {
            let nextActive = window.shown()?.extensionTab
            let previousActive = activeTabs[id]
            guard nextActive !== previousActive else { continue }
            if let nextActive {
                controller.didActivateTab(nextActive, previousActiveTab: previousActive)
            }
            activeTabs[id] = nextActive
        }
    }
}
