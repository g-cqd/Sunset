extension Screen {
    /// Lines of text (printable ASCII, CR, LF) written within one access to the cells, the row map and the dirty rows (`LineRun`), where one run or
    /// control at a time paid for those on every line: a flood of short lines (`y CR LF`) spent most of its time there. Insert mode, a character set
    /// other than ASCII, the newline mode, the alternate screen (its pictures move with a scroll) and a pen or an erased cell not interned yet go
    /// one at a time (`printLinesApart`), as before.
    public mutating func printLines(_ text: Span<UInt8>) {
        guard !modes.insert, activeCharset == .ascii, !modes.newLine, !isAlternate, penIDIsCurrent, eraseIDIsCurrent
        else {
            printLinesApart(text)
            return
        }
        var state = LineRun.State(
            row: row,
            column: column,
            pendingWrap: pendingWrap,
            joinable: joinable,
            lastPrinted: lastPrinted,
            lastHead: lastHead,
            top: top,
            bottom: bottom,
            rows: rows,
            columns: columns,
            autoWrap: modes.autoWrap,
            pen: penID,
            blank: Cell(scalar: 0, width: .narrow, style: eraseID),
            savesHistory: top == 0
        )
        // Taken out of the screen for the run, so that holding them does not hold the screen (its history is written meanwhile).
        var cells = ContiguousArray<Cell>()
        var meta = ContiguousArray<Int32>()
        var dirty = ContiguousArray<Bool>()
        swap(&cells, &grid.cells)
        swap(&meta, &grid.meta)
        swap(&dirty, &writtenRows)
        cells.withUnsafeMutableBufferPointer { cells in
            meta.withUnsafeMutableBufferPointer { meta in
                dirty.withUnsafeMutableBufferPointer { dirty in
                    let buffers = LineRun.Buffers(cells: cells, meta: meta, dirty: dirty)
                    LineRun.write(text, &state, buffers, history: &scrollback)
                }
            }
        }
        swap(&cells, &grid.cells)
        swap(&meta, &grid.meta)
        swap(&dirty, &writtenRows)
        row = state.row
        column = state.column
        pendingWrap = state.pendingWrap
        joinable = state.joinable
        lastPrinted = state.lastPrinted
        lastHead = state.lastHead
        if state.marked { generation &+= 1 }
    }
}
