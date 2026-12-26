import Foundation
import SunsetPane
import SunsetShell
import SunsetSiteData
import SunsetWeb
import SunsetWebModel
import SwiftUI

/// Where the pages a page opens go: a tab right after it, not shown; a split beside it; a window of its own.
@MainActor enum WebOpening {
    /// Gives `page` its way of placing what it opens, in the window `tabs`, and of saving what changes.
    static func wire(_ page: WebContent, in tabs: TabsModel) {
        page.onChange = { SessionStore.shared.scheduleSave() }
        page.history = page.isPrivate ? nil : AppHistory.shared
        page.historyProfile = { [weak tabs] in
            tabs.map { AppSpaces.all.profiles.profile(of: $0.space.space).profile.id.uuidString }
        }
        page.onNotify = { [weak page] note in
            if let page { AppWebNotifications.shared.post(note, from: page) }
        }
        page.onNotificationClose = { [weak page] id in
            if let page { AppWebNotifications.shared.close(id, from: page) }
        }
        page.currentSpace = { [weak tabs] in
            guard let tabs, !tabs.isPrivateWindow, AppSpaces.all.contains(tabs.space) else { return nil }
            return tabs.space.space.id
        }
        page.spaceChoices = {
            AppSpaces.all.spaces.count > 1 ? AppSpaces.all.spaces.map { ($0.space.id, $0.space.name) } : []
        }
        page.openInSpace = { [weak tabs, weak page] url, id in
            // The window goes to the site's Space and opens it there, as that Space's (its profile's logins).
            guard let tabs, page?.currentSpace() != nil, let target = AppSpaces.all.space(id) else { return }
            tabs.show(space: target, in: AppSpaces.all)
            tabs.newTab(PaneDescriptor(kind: WebContent.kind, state: ["url": url.absoluteString]))
        }
        // A tab a link opened, swiped back before it went anywhere: closed, its opener's page shown again.
        page.tabRequest = { [weak tabs, weak page] request in
            guard let tabs, let page else { return false }
            switch request {
                case .canBackOut: return tabs.canBackOut(of: page)
                case .backOut:
                    if tabs.paneUnder(peek: page) != nil {
                        return withAnimation(Design.Peek.dismissAnimation) {
                            tabs.backOut(of: page, stopPeekImmediately: false)
                        }
                    }
                    return tabs.backOut(of: page)
                case .backOutProgress(let progress):
                    guard let pane = tabs.paneUnder(peek: page) else { return false }
                    tabs.peekSwipes[pane] = progress
                    return true
                case .peek(let url): return peek(url, from: page, in: tabs)
            }
        }
        page.onOpen = { [weak tabs, weak page] opened, placement in
            guard let tabs, let page else { return }
            wire(opened, in: tabs)
            switch placement {
                case .tabAfter, .privateTab:
                    tabs.insertTab(opened, after: page, show: AppConfiguration.shared.focusesOpenedTabOrPeek)
                case .opened:
                    tabs.insertTab(opened, after: page, show: AppConfiguration.shared.showsOpenedPages)
                case .splitRight: tabs.split(.right, with: opened, beside: page)
                case .splitDown: tabs.split(.bottom, with: opened, beside: page)
                case .window:
                    AppActions.shared.handoff.append(opened)
                    AppActions.shared.openTerminalWindow()
                case .popup:
                    PopupWindowStore.shared.open(opened, openerSpace: page.currentSpace())
            }
        }
    }

    /// A link of a pinned or favourite page to another site opens over the page (`docs/design/0010-peek-overlay.md`).
    private static func peek(_ url: URL, from page: WebContent, in tabs: TabsModel) -> Bool {
        guard AppConfiguration.shared.peeksFromKept, tabs.isKept(page),
            PeekRules.peeks(from: page.url, to: url, registrable: { suffixes?.registrableDomain(of: $0) })
        else { return false }
        let peek = WebContent(url: url, settings: page.settings)
        wire(peek, in: tabs)
        let opened = withAnimation(Design.Peek.appearAnimation) { tabs.openPeek(peek, over: page) }
        if opened { peek.focusPage() }
        return opened
    }

    /// The public suffix list, read once.
    private static let suffixes = try? PublicSuffixList.bundled()
}
