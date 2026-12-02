/// The design's plain measures (opacities, optical offsets, system sizes): numbers the model may read, no UI framework.
extension Design {
    /// Fills and lines, as opacities of the primary colour unless said otherwise.
    package enum Fill {
        package static let faint = 0.04
        /// Over a page while its dialog waits: the page is seen, not used.
        package static let veil = 0.3
        package static let hover = 0.07
        package static let pressed = 0.16
        /// A row that is open (every tab, an open kept entry), at rest and under the pointer; a kept entry that is not open has no fill and is
        /// not dimmed.
        package static let open = 0.06
        /// A selected thing (primary), at rest and under the pointer.
        package static let selected = 0.14
        package static let selectedHover = 0.2
        /// The tab shown, against the other open ones (0.06): clearly apart, in a window at the back too (n114: the shown tab
        /// at 0.14, and 0.08 at the back, was hardly told from them).
        package static let tabSelected = 0.22
        package static let tabSelectedHover = 0.28
        package static let tabSelectedInactive = 0.15
        package static let tabSelectedInactiveHover = 0.2
        /// A row among several selected, and a place a drag would drop into (the accent at these opacities).
        package static let marked = 0.18
        package static let markedHover = 0.26
        /// The shown row among several selected: the selection's accent, stronger.
        package static let markedShown = 0.34
        package static let markedShownHover = 0.42
        /// Where a drag would land: a white veil and edge, blended with what is under it (white, blended in the
        /// chrome).
        package static let dropVeil = 0.14
        package static let dropEdge = 0.45
        package static let target = 0.22
        /// A busy tab whose close was clicked once (red), at rest and under the pointer; its outline; its close button.
        package static let armed = 0.2
        package static let armedHover = 0.28
        package static let armedLine = 0.65
        package static let armedButton = 0.7
        package static let armedButtonHover = 0.85
        /// The accent pressed: a selected choice row while the mouse is down.
        package static let accentPressed = 0.8
        /// Secondary text on the accent (a selected choice row's subtitle).
        package static let inkSecondary = 0.75
        /// A sidebar row being dragged, in the place it left: empty, its room kept until the drop (the owner, 2026-12-02).
        package static let draggedAway = 0.0
        /// Behind the command bar, over the window (black).
        package static let backdrop = 0.18
        /// A separator drawn as a fill (primary), and a divider made fainter.
        package static let separator = 0.18
        package static let fainterDivider = 0.5
        /// A choice that does not apply (the icon picker's colours with no symbol, its categories while searching).
        package static let notApplicable = 0.4
        /// A folder's own icon while it is collapsed.
        package static let collapsedIcon = 0.7
        /// A field's fill (primary at this opacity), and a private page's dark one (black).
        package static let field = 0.08
        package static let darkField = 0.7
        package static let openHover = 0.1
        /// A floating surface's colour fill is at least this opaque, so that its text reads over a page; the window keeps the tint's own alpha.
        package static let floatingMinimum = 0.85
        /// Under the window's address bar's surface (black), for its text over a light page.
        package static let barShade = 0.5
        /// The floating bar's tint at its edge, fading into the page: stronger than a group's, its text over any page.
        package static let floatingBarShade = 0.8
        /// Tint shared by floating preview cards and popovers over the page: legible over a bright page without
        /// going nearly black in dark mode.
        package static let popoverShade = 0.35
        /// A dimming layer (Apple's figure for one under clear glass).
        package static let scrim = 0.35
        /// The accent line of the focused card.
        package static let focusLine = 0.85
    }

    /// Where the accent comes from (`appearance.accent`).
    /// Measures that come from the system's own parts, not the grid: each says where it comes from.
    package enum System {
        /// From one traffic light's left edge to the next's, as AppKit places the standard window buttons (23 pt, measured on macOS 26).
        package static let lightsPitch = 23.0
        /// The room the three traffic lights take at a window's leading edge with no title bar (their inset, three buttons and two gaps:
        /// 8 + 14 + 9 + 14 + 9 + 14, rounded up), kept clear for the built-in tab bar at the top.
        package static let lightsClearance = 72.0
        /// From the window's top to the command bar: under the title bar's height (52) and a hairline's room, where Spotlight sits.
        package static let commandBarTop = 56.0
    }

    /// Measures the grid gets wrong to the eye, each named, with its reason and its measurement (design 0003 §4).
    package enum Optical {
        /// A row's glyph frame to its text: the glyph's ink as far from the text as from the row's edge (8.5 pt, measured on a selected
        /// sidebar row). With the glyph's 15 pt ink in an 18 pt frame, 7.
        package static let glyphToText = 7.0
        /// A filled container flush with a hairline looks larger than the line: it is drawn one stroke inside (`SidebarHeader`).
        package static func insideHairline(_ hairlineWidth: Double) -> Double {
            hairlineWidth
        }
        /// The address field's leading mark (the lock, the private eye) to its text: the mark's ink as far from the text as from the field's
        /// edge (10 pt, measured on the field; the row rule).
        package static let fieldGlyphToText = 6.5
        /// A folder's initial: its size and how far below the symbol's centre it sits, so that it is centred in the folder's body under its
        /// tab.
        package static let folderInitialSize = 6.5
        package static let folderInitialDrop = 1.75
        /// A file's symbol in a download's thumbnail: half the thumbnail.
        package static let thumbnailSymbol = 0.5
        /// A tab's picture in the share panel: as tall as a window of 16 by 10 is.
        package static let sharePreviewRatio = 10.0 / 16.0
        /// The per-site rows in Settings > Websites start under the site's name (not measured).
        package static let siteRowsIndent = 26.0
    }
}
