import Testing

@testable import SunsetShell

/// The address bar's menu lists the page's own items, then the shown tab's or kept entry's menu: that menu leaves them out.
/// On a pinned or favourite page they were listed twice, Copy Address three times (the owner, 2026-12-07).
@Suite("A menu in the address bar leaves out what the address bar lists")
struct RowMenuScopeTests {
    @Test func `the address bar's menu leaves out the page's items, a row's menu keeps them`() {
        #expect(!RowMenuScope.addressBar.listsPageActions)
        #expect(RowMenuScope.row.listsPageActions)
    }

    @Test func `Copy Address is offered once: by the page's items, else by the row`() {
        // The address bar offers it first for its one page.
        #expect(!RowMenuScope.addressBar.copiesAddress(rows: 1, rowListsPageActions: true))
        #expect(!RowMenuScope.addressBar.copiesAddress(rows: 1, rowListsPageActions: false))
        // A row of an open page lists the page's Copy Address; a closed kept entry's row has only its own.
        #expect(!RowMenuScope.row.copiesAddress(rows: 1, rowListsPageActions: true))
        #expect(RowMenuScope.row.copiesAddress(rows: 1, rowListsPageActions: false))
        // Several rows: their addresses together, wherever.
        #expect(RowMenuScope.row.copiesAddress(rows: 3, rowListsPageActions: true))
    }
}
