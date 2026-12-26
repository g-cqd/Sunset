import SunsetPane
import SunsetShell
import SunsetTerminal
import SunsetWeb

/// What only a terminal has (its font, its screen, copy and paste): the shell's tab model knows no kind of content, the app knows this one.
extension TabsModel {
    /// The terminal in `pane`, when that is what it holds.
    func terminal(_ pane: PaneID) -> TerminalModel? {
        content(pane) as? TerminalModel
    }
    var selectedTerminal: TerminalModel? {
        shownPane.flatMap(terminal)
    }
    /// The terminals reachable from this window (tabs, splits, pinned/favorite entries) so scheme, font, and color
    /// changes reach background tabs as well as the active one.
    var allTerminals: [TerminalModel] {
        var seen = Set<ObjectIdentifier>()
        var result: [TerminalModel] = []
        let candidates: [any PaneContent] =
            drawnPanes.compactMap(content) + everyContent + Array(peeks.values)
        for item in candidates {
            guard let model = item as? TerminalModel else { continue }
            if seen.insert(ObjectIdentifier(model)).inserted { result.append(model) }
        }
        return result
    }
    /// The pages of the window, shown or not.
    var allPages: [WebContent] {
        contents.values.compactMap { $0 as? WebContent }
    }
}
