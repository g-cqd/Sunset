internal import SunsetCore

extension CPURenderer {
    struct DirtyContext {
        var full: Bool
        var blinkChanged: Bool
        var markedRow: Int?
        var selectionRows: ClosedRange<Int>?
    }

    func renderDirtyRows(
        screen: Screen,
        frame: Frame,
        context: DirtyContext,
        walk: inout Walk,
        surface: inout Surface
    ) {
        let placed = context.full ? nil : moveScrolledRows(screen, frame: frame, surface: &surface)
        let cursorMoved = frame.cursor != lastCursor
        let markedChanged = frame.markedText != lastMarkedText || context.markedRow != lastMarkedRow
        let selectionChanged = frame.selection != lastSelection
        for row in 0 ..< screen.rows {
            let touchesCursor = cursorMoved && (frame.cursor?.row == row || lastCursor?.row == row)
            let touchesMarked = markedChanged && (row == context.markedRow || row == lastMarkedRow)
            let touchesSelection =
                selectionChanged
                && ((context.selectionRows?.contains(row) ?? false) || (lastSelectionRows?.contains(row) ?? false))
            let blinks = context.blinkChanged && blinkRows[row]
            let stale = screen.isDirty(row: row) && placed?[row] != true
            guard context.full || blinks || touchesCursor || touchesMarked || touchesSelection || stale else {
                continue
            }
            drawRow(row, frame: frame, walk: &walk, surface: &surface)
        }
    }

    func drawRow(_ row: Int, frame: Frame, walk: inout Walk, surface: inout Surface) {
        rowsDrawn += 1
        noteChanged(
            pixelRows: metrics.originY + row * metrics.cellHeight ... metrics.originY + (row + 1) * metrics.cellHeight
                - 1
        )
        blinkRows[row] = false
        // The row's strip is cleared first so that nothing of an earlier frame shows through.
        fill(
            &surface,
            x: 0,
            y: metrics.originY + row * metrics.cellHeight,
            width: surface.width,
            height: metrics.cellHeight,
            color: Surface.pack(frame.background, alpha: frame.backgroundAlpha)
        )
        drawImages(row: row, layer: .underBackgrounds, frame: frame, surface: &surface)
        if hasImages(row: row, in: .underText, frame: frame) {
            // Kitty's middle layer: the cells' backgrounds, the images, then the text over them.
            cellPass = .backgrounds
            drawCells(row: row, frame: frame, walk: &walk, surface: &surface)
            drawImages(row: row, layer: .underText, frame: frame, surface: &surface)
            cellPass = .marks
            drawCells(row: row, frame: frame, walk: &walk, surface: &surface)
            cellPass = .all
        } else {
            drawCells(row: row, frame: frame, walk: &walk, surface: &surface)
        }
        drawImages(row: row, layer: .overText, frame: frame, surface: &surface)
        if frame.hoveredLink != 0 { underlineHoveredLink(row: row, frame: frame, surface: &surface) }
        if frame.markedText != nil { drawMarkedText(row: row, frame: frame, walk: &walk, surface: &surface) }
    }

    /// The row's cells, left to right, as `cellPass` says: a run shaped together where ligatures are on, a blank cell in the
    /// default style skipped (the strip was cleared to the background already).
    private func drawCells(row: Int, frame: Frame, walk: inout Walk, surface: inout Surface) {
        let plainRow =
            frame.cursor?.row != row && frame.selection == nil && frame.search.isEmpty && frame.hoveredLink == 0
        let cells = frame.row(row)
        var column = 0
        while column < frame.columns {
            let cell = cells[column]
            if cell.width == .spacerTail {
                column += 1
                continue
            }
            if ligatures,
                let length = drawRun(
                    row: row,
                    column: column,
                    cells: cells,
                    frame: frame,
                    walk: &walk,
                    surface: &surface
                )
            {
                column += length
                continue
            }
            // A blank cell in the default style, with no cursor, selection or link on the row, draws nothing: the strip was cleared to the background already.
            if cell.styleID == 0, cell.width == .narrow, cell.scalar == 0 || cell.scalar == 0x20, plainRow {
                column += 1
                continue
            }
            let span =
                cell.width == .wide && column + 1 < frame.columns
                    || spills(cell, at: column, row: row, cells: cells, frame: frame) ? 2 : 1
            drawCell(
                cell,
                at: Placement(row: row, column: column, span: span),
                frame: frame,
                walk: &walk,
                surface: &surface
            )
            column += span
        }
    }

    func noteChanged(pixelRows rows: ClosedRange<Int>) {
        if let known = changedPixelRows {
            changedPixelRows = min(known.lowerBound, rows.lowerBound) ... max(known.upperBound, rows.upperBound)
        } else {
            changedPixelRows = rows
        }
    }

    /// Whether a symbol of the private use areas (icons: SF Symbols, Nerd Fonts) is drawn over its cell and the next, as large as the font draws it: when
    /// the next cell is blank, in the same style, and the cursor is on neither. Otherwise it is kept to its cell (the glyph source scales it down to fit).
    /// Other terminals do the same (Ghostty draws such a symbol over two cells when a space follows it).
    func spills(_ cell: Cell, at column: Int, row: Int, cells: RowCells, frame: Frame) -> Bool {
        guard cell.width == .narrow, !cell.isCluster, Self.isPrivateUse(cell.scalar), column + 1 < frame.columns else {
            return false
        }
        let next = cells[column + 1]
        guard next.width == .narrow, next.scalar == 0 || next.scalar == 0x20, next.styleID == cell.styleID else {
            return false
        }
        if let cursor = frame.cursor, cursor.row == row, cursor.column == column || cursor.column == column + 1 {
            return false
        }
        return true
    }

    /// The private use areas: the BMP's, and planes 15 and 16.
    static func isPrivateUse(_ scalar: UInt32) -> Bool {
        (0xE000 ... 0xF8FF).contains(scalar) || (0xF_0000 ... 0x10_FFFD).contains(scalar)
    }
}
