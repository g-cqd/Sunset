/// Where a row's menu is shown, and so which of its items it leaves to what is shown with it.
///
/// The address bar's menu lists the page's own items first (Copy Address, Reload, Reload As, Site Settings), then the menu
/// of the tab or kept entry it shows. That menu, written for the sidebar, listed its page's items again, and a kept
/// entry's added Copy Address once more: on a pinned or favourite page the address bar's menu had Reload, Copy Address and
/// Site Settings twice (the owner, 2026-12-07; a tab's had been fixed on 2026-11-18).
enum RowMenuScope: Equatable {
    /// The sidebar, a split's part, the built-in tab bar: the menu is all there is.
    case row
    /// After the address bar's own items, which already act on the shown page.
    case addressBar

    /// Whether the menu lists the page's own items (`PaneContent.menuActions`).
    var listsPageActions: Bool {
        self == .row
    }

    /// Whether the menu offers Copy Address for its one row: never in the address bar, which offers it first.
    func copiesAddress(rows: Int, rowListsPageActions: Bool) -> Bool {
        rows > 1 || (self == .row && !rowListsPageActions)
    }
}
