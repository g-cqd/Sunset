package import SunsetPane
internal import SunsetRuntime

/// A peek over a kept page (`docs/design/0010-peek-overlay.md`): a page of another site a link of a pinned or favourite page
/// opened, over that page's pane, until it is closed or made a tab of Today.
extension TabsModel {
    /// Whether `content` is shown in a pane a pinned or favourite entry keeps: what a link of it may peek over.
    package func isKept(_ content: any PaneContent) -> Bool {
        pane(of: content).flatMap { keeper(ofPane: $0) } != nil
    }

    /// Shows `peek` over the pane of `page`, a kept page; one peek a pane, a new one replacing the one before. False, and
    /// nothing done, when `page` is in no kept pane.
    @discardableResult
    package func openPeek(_ peek: any PaneContent, over page: any PaneContent) -> Bool {
        guard let pane = pane(of: page), keeper(ofPane: pane) != nil else { return false }
        peeks[pane]?.stop()
        peeks[pane] = peek
        peekSwipes[pane] = nil
        return true
    }

    /// The peek over `pane`, if one is open.
    package func peek(over pane: PaneID) -> (any PaneContent)? {
        peeks[pane]
    }

    /// The pane `content` peeks over, when it is a peek.
    package func paneUnder(peek content: any PaneContent) -> PaneID? {
        peeks.first { $0.value === content }?.key
    }

    /// Closes the peek over `pane`; the kept page is as it was.
    /// Pass `stopImmediately: false` when animating the overlay out so the web view stays composited through the
    /// exit transition before tearing down.
    package func closePeek(over pane: PaneID, stopImmediately: Bool = true) {
        guard let peek = peeks.removeValue(forKey: pane) else { return }
        peekSwipes[pane] = nil
        if stopImmediately {
            peek.stop()
        } else {
            let runtime = self.runtime
            runtime.task { @MainActor in
                await runtime.sleep(for: .milliseconds(280))
                peek.stop()
            }
        }
    }

    /// Makes the peek over `pane` a tab of Today, right after the selected tab of Today, shown, with its history.
    package func expandPeek(over pane: PaneID) {
        guard let peek = peeks.removeValue(forKey: pane) else { return }
        peekSwipes[pane] = nil
        let index = workspace.selectedIndex.map { $0 + 1 } ?? workspace.count
        register(peek, as: workspace.addTab(at: index, show: true))
        onChange()
    }

    /// What the window's commands and its address bar act on: the peek over the shown pane, else the shown pane's content.
    package var actingContent: (any PaneContent)? {
        guard let pane = shownPane else { return nil }
        return peeks[pane] ?? content(pane)
    }
}
