import SunsetAppCore
import SunsetConfig
import SunsetHost
import SunsetMetrics
import SunsetPane
import SunsetShell
import SunsetShellBridge
import SunsetWeb
import SwiftUI

/// Where the address of the focused page is typed: the field at the top of the docked sidebar, the window bar (also while the sidebar is
/// not docked), or a row in each page. Nothing while a terminal has the keyboard.
extension TerminalScene {
    /// The page the address bar shows and edits: a peek's while one is open over the shown pane.
    var focusedPage: WebContent? {
        tabs.actingContent as? WebContent
    }

    /// The placement the settings ask for (`Configuration.addressPlace`).
    var addressPlace: Configuration.Web.AddressPlace {
        configuration.addressPlace
    }

    /// The built-in tab bar holds the address: the selected tab is the field, back and forward after the window's buttons;
    /// the window bar does not come out.
    var addressInTabBar: Bool {
        presentation.showsBuiltInBar && addressPlace == .window
    }

    private var tabBarAtTop: Bool {
        configuration.tabs.bar.position == .top
    }

    var tabBarNavigation: AnyView? {
        guard addressInTabBar, let page = focusedPage else { return nil }
        return AnyView(PageNavigation(content: page, atTop: tabBarAtTop, flat: true))
    }

    /// The selected local file (HTML, SVG, Markdown, text document, PDF, picture, audio or video): its path goes
    /// where a page's address does across sidebar, tab-bar, and floating window address bars.
    var focusedFile: LocalFileAddress? {
        LocalFileAddress.from(tabs.selectedContent)
    }

    var tabBarAddress: AnyView? {
        guard addressInTabBar else { return nil }
        guard let page = focusedPage else {
            return focusedFile.map { file in
                AnyView(
                    FileAddressField(file: file, tabs: tabs)
                        .environment(\.controlRadius, Design.TabCapsules.radius)
                        .environment(\.controlHeight, Design.TabCapsules.height)
                        .environment(\.controlPadding, Design.BarGroup.fieldPadding)
                        .id(file.identity)
                )
            }
        }
        return AnyView(
            AddressField(content: page, place: tabBarAtTop ? .top : .bottom, reload: true) { typing in
                tabBarTyping = typing
            }
            .environment(\.controlRadius, Design.TabCapsules.radius)
            .environment(\.controlHeight, Design.TabCapsules.height)
            .environment(\.controlPadding, Design.BarGroup.fieldPadding)
            .id(ObjectIdentifier(page))
        )
    }

    /// The sidebar's field, always there: the focused page's address, or the focused file's path, where pages have it in the
    /// sidebar, else the field where a search, an address or a tab is typed.
    var sidebarAddress: AnyView? {
        guard addressPlace == .sidebar else { return AnyView(SidebarCommandField(tabs: tabs)) }
        guard let page = focusedPage else {
            guard let file = focusedFile else { return AnyView(SidebarCommandField(tabs: tabs)) }
            return AnyView(FileAddressField(file: file, tabs: tabs).id(file.identity))
        }
        return AnyView(
            AddressField(content: page, reload: true, menu: AnyView(ShownTabMenu(tabs: tabs)))
                .id(ObjectIdentifier(page))
        )
    }

    /// The window's address bar and its list, in one glass container (they render together; spacing 0: they do not blend at rest).
    func windowAddressBar(card: PaneCardShape?) -> some View {
        // The list of the sidebar's field or the window bar's, as wide as the content: under the field, or over the bar at the bottom.
        let atTop =
            addressInTabBar ? tabBarAtTop : addressPlace == .sidebar || configuration.web.windowBar == .top
        return GlassEffectContainer(spacing: 0) {
            ZStack(alignment: atTop ? .top : .bottom) {
                if addressPlace == .window, !addressInTabBar, let page = focusedPage {
                    // In a split with `web.splitBar` margin, across the panes in the margin it opens, over no page: no blur.
                    WindowAddressBar(
                        content: page,
                        atTop: configuration.web.windowBar == .top,
                        card: barInMargin ? nil : card,
                        inset: barInMargin ? splitGap : Design.Space.m,
                        hostsFind: hostsFind
                    ) { out in barOut = out }
                    .id(ObjectIdentifier(page))
                    .environment(\.barBlur, barInMargin ? .none : configuredBarBlur)
                } else if addressPlace == .window, !addressInTabBar, let file = focusedFile {
                    WindowFileAddressBar(
                        file: file,
                        tabs: tabs,
                        atTop: configuration.web.windowBar == .top,
                        card: barInMargin ? nil : card,
                        inset: barInMargin ? splitGap : Design.Space.m
                    ) { out in barOut = out }
                    .id(file.identity)
                    .environment(\.barBlur, barInMargin ? .none : configuredBarBlur)
                }
                AddressSuggestionList(typing: addressTyping, places: [.top, .bottom])
                    .padding(
                        atTop ? .top : .bottom,
                        addressPlace == .window && !addressInTabBar ? Design.Space.m + Design.Size.bar : 0
                    )
                    // Beside the floating sidebar whose field is typed in, not under it.
                    .padding(sidebarSide.edge, floatingFieldInset)
                    .frame(maxHeight: .infinity, alignment: atTop ? .top : .bottom)
            }
        }
    }

    /// How far the floating sidebar reaches over the panes, from the window's edge, while its field holds the address: the panel's
    /// width and its margin (as `FloatingSidebar` lays it out).
    var floatingFieldInset: Double {
        guard floatsSidebar, addressPlace == .sidebar else { return 0 }
        return configuration.sidebar.width
            + LibrarySidebar.extraWidth(tabs, ShellSettings(configuration), floating: true)
    }

    /// The split's window bar goes in a margin above the panes (`web.splitBar`; at the top edge only).
    var barInMargin: Bool {
        addressPlace == .window && configuration.web.splitBar == .margin && configuration.web.windowBar == .top
            && tabs.shownItem?.isSplit == true
    }

    /// The margin it opens while it is out: the bar and the split's gap under it (the same gap is above it, where the panes' tops were).
    var splitBarInset: Double {
        barInMargin && barOut ? Design.Size.bar + splitGap : 0
    }

    /// The space between a split's cards, and between them and the window's edge (as `PaneArea` lays them out).
    var splitGap: Double {
        configuration.sidebarDocked ? configuration.sidebar.padding : configuration.layout.paneGap
    }

    /// The window bar shows the focused page's find bar in its row: at the top, over the focused pane (in the split's margin the
    /// panes have moved down and the find bar stays in its own).
    var hostsFind: Bool {
        addressPlace == .window && configuration.web.windowBar == .top && !barInMargin && !addressInTabBar
    }

    var configuredBarBlur: BarBlurChoice {
        BarBlurChoice(rawValue: configuration.appearance.barBlur.rawValue) ?? .variable
    }

    /// The corners of the pane area that are corners of the window: a docked sidebar covers the corners on its side, the built-in bar those at its edge.
    var areaWindowCorners: CornerSet {
        var corners = CornerSet.all
        if configuration.sidebarDocked {
            corners.subtract(sidebarSide == .left ? [.topLeading, .bottomLeading] : [.topTrailing, .bottomTrailing])
        }
        if tabs.showsHistory {
            corners.subtract(sidebarSide == .left ? [.topTrailing, .bottomTrailing] : [.topLeading, .bottomLeading])
        }
        // The built-in bar floats over the pane area: the area keeps the window's corners.
        return corners
    }

    /// The panel on the side opposite the tabs: History, Documents or Downloads, by the switch at its foot. Placed as
    /// the docked sidebar is: its margin on the window's edge and top.
    var historyPanel: some View {
        let side: Configuration.Side = sidebarSide == .left ? .right : .left
        let settings = ShellSettings(configuration)
        return SectionPanel(
            tabs: tabs,
            section: tabs.sections.opposite,
            buttons: SidebarButtons(layout: settings.layout, margin: configuration.sidebar.padding, panelRadius: nil),
            sort: settings.sidebar.documentSort,
            place: .opposite
        )
        .padding(.top, configuration.sidebar.padding)
        .padding(side.edge, configuration.sidebar.padding)
        .frame(width: configuration.sidebar.width)
        .frame(maxHeight: .infinity)
        .transition(.move(edge: side.moveEdge).combined(with: .opacity))
    }

    /// A private window's first page: its pages share one store unless `web.privateWindowShares` says not.
    func startPrivate() {
        AppActions.shared.pendingPrivateWindow = false
        tabs.becomePrivate(group: UUID(), shares: configuration.web.privateWindowShares)
        tabs.newTab(PaneContentKinds.newPage)
    }
}

extension TerminalScene {
    /// A page not loaded shows its site's icon, kept, while tabs show sites' icons (`web.tabIcon`); not a private
    /// page's.
    var savedPicture: SavedPictures {
        guard configuration.web.tabIcon == .favicon else { return SavedPictures() }
        return SavedPictures(source: 1) { saved in
            guard saved.state["private"] != "1", let host = saved.state["url"].flatMap(URL.init(string:))?.host(),
                let image = FaviconStore.shared.image(for: host, profile: PaneContentKinds.profile(of: tabs))
            else { return nil }
            return image.panePicture.map(PaneGlyph.image)
        }
    }
}
