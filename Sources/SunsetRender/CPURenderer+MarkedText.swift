internal import SunsetCore

/// Renders uncommitted dead-key and IME preedit text inline at the cursor cell with a subtle highlight
/// background and accent underline (matching Kitty's preedit cue so decomposed accents are immediately visible).
extension CPURenderer {
    /// Blends `foreground` subtly into `background` (22%) so marked text stands out gently on both dark and light themes.
    static func markedBackground(background: RGB, foreground: RGB) -> RGB {
        func mix(_ bg: UInt8, _ fg: UInt8) -> UInt8 {
            UInt8((Int(bg) * 78 + Int(fg) * 22) / 100)
        }
        return RGB(
            mix(background.red, foreground.red),
            mix(background.green, foreground.green),
            mix(background.blue, foreground.blue)
        )
    }

    /// Draws `frame.markedText` on `row` when `row` is the live cursor row.
    func drawMarkedText(row: Int, frame: Frame, walk: inout Walk, surface: inout Surface) {
        guard frame.scrolledBack == 0,
            let marked = frame.markedText, !marked.isEmpty,
            row == frame.screen.cursorRow,
            frame.columns > 0
        else { return }
        let clusters = marked.clusters
        guard !clusters.isEmpty else { return }
        let totalWidth = clusters.reduce(0) { $0 + $1.span }
        let cursorColumn = min(max(frame.screen.cursorColumn, 0), frame.columns - 1)
        var column = MarkedText.markedTextStartColumn(
            cursorColumn: cursorColumn,
            preeditWidth: max(1, totalWidth),
            gridColumns: frame.columns
        )
        let highlight = Self.markedBackground(background: frame.background, foreground: frame.foreground)
        let highlightPacked = Surface.pack(highlight)
        let underlineColor =
            frame.palette.cursor == frame.background ? frame.foreground : frame.palette.cursor
        let underlinePacked = Surface.pack(underlineColor)
        let underlineHeight = max(2, metrics.lineThickness)
        let underlineY = min(metrics.underlineY, max(0, metrics.cellHeight - underlineHeight))
        let rowY = metrics.originY + row * metrics.cellHeight

        for cluster in clusters {
            guard column < frame.columns else { break }
            let span = (cluster.span == 2 && column + 1 < frame.columns) ? 2 : 1
            let box = Box(
                x: metrics.paddingX + column * metrics.cellWidth,
                y: rowY,
                width: span * metrics.cellWidth
            )
            fill(&surface, x: box.x, y: box.y, width: box.width, height: metrics.cellHeight, color: highlightPacked)
            let glyph = markedGlyph(for: cluster.text, wide: span == 2, table: &walk.glyphs)
            if glyph != 0 {
                blit(glyph, of: walk.glyphs, into: &surface, cell: box, color: frame.foreground)
            }
            fill(
                &surface,
                x: box.x,
                y: rowY + underlineY,
                width: box.width,
                height: underlineHeight,
                color: underlinePacked
            )
            column += span
        }
    }

    private func markedGlyph(for text: String, wide: Bool, table: inout GlyphTable) -> UInt32 {
        let scalars = text.unicodeScalars
        if scalars.count == 1, let scalar = scalars.first, scalar.value < GlyphTable.directLimit {
            let variant = GlyphTable.variant(bold: false, italic: false, wide: wide)
            let known = table.direct(scalar.value, variant: variant)
            if known != GlyphTable.unknown { return known }
            let made = table.number(
                BuiltInGlyphs.bitmap(for: scalar.value, metrics: metrics, columns: wide ? 2 : 1)
                    ?? glyphs.glyph(for: text, bold: false, italic: false, columns: wide ? 2 : 1, metrics: metrics)
            )
            table.setDirect(scalar.value, variant: variant, to: made)
            return made
        }
        let cacheKey = "\(wide ? "W:" : "N:")\(text)"
        if let cached = markedGlyphCache[cacheKey] { return cached }
        let made = table.number(
            glyphs.glyph(for: text, bold: false, italic: false, columns: wide ? 2 : 1, metrics: metrics)
        )
        markedGlyphCache[cacheKey] = made
        return made
    }
}
