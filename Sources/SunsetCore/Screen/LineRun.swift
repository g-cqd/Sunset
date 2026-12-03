/// Lines of text (printable ASCII, carriage returns, line feeds) written on a screen's buffers, held for the whole run (`Screen.printLines`): what
/// `putASCIIRun`, `carriageReturn`, `lineFeed` and `wrap` do, without a uniqueness check of the cells, the row map and the dirty rows on every line,
/// a call through the grid for each, or a pass of the parser's loop for each control. One at a time stays the reference (`LineRunTests`).
enum LineRun {
    /// The cursor and what a line needs of the screen, copied from it for the run and back after.
    struct State {
        var row: Int
        var column: Int
        var pendingWrap: Bool
        var joinable: Bool
        var lastPrinted: UInt32
        var lastHead: (row: Int, column: Int)
        /// A row was marked dirty: the screen's generation moves.
        var marked = false
        let top: Int
        let bottom: Int
        let rows: Int
        let columns: Int
        let autoWrap: Bool
        /// The pen's style and the erased cell's: interned before the run.
        let pen: UInt16
        let blank: Cell
        /// A line that scrolls off the top of the region goes to the history (the region starts at the top, on the main screen).
        let savesHistory: Bool
    }

    /// The screen's cells, row map (`Grid.meta`) and dirty rows.
    struct Buffers {
        let cells: UnsafeMutableBufferPointer<Cell>
        let meta: UnsafeMutableBufferPointer<Int32>
        let dirty: UnsafeMutableBufferPointer<Bool>
    }

    static func write(_ text: Span<UInt8>, _ state: inout State, _ buffers: Buffers, history: inout Scrollback) {
        var index = 0
        while index < text.count {
            let byte = text[index]
            if byte == 0x0D {
                state.column = 0
                state.pendingWrap = false
                state.joinable = false
                index += 1
            } else if byte == 0x0A {
                state.joinable = false
                lineFeed(&state, buffers, history: &history)
                index += 1
            } else {
                index = print(text, from: index, &state, buffers, history: &history)
            }
        }
    }

    /// `putASCIIRun` in the ASCII character set, on the text from `start` up to its next line end.
    /// - Returns: the index of that line end, or the text's end.
    private static func print(
        _ text: Span<UInt8>,
        from start: Int,
        _ state: inout State,
        _ buffers: Buffers,
        history: inout Scrollback
    ) -> Int {
        var index = start
        while index < text.count, text[index] >= 0x20 {
            if state.pendingWrap {
                state.pendingWrap = false
                if state.autoWrap { wrap(&state, buffers, history: &history) }
            }
            let physical = Int(buffers.meta[state.row])
            let used = state.rows + physical
            let room = min(state.columns - state.column, text.count - index)
            let take =
                state.column < Int(buffers.meta[used])
                ? overwrite(text, from: index, room: room, row: physical, state, buffers)
                : fill(
                    text,
                    from: index,
                    room: room,
                    at: physical * state.columns + state.column,
                    pen: state.pen,
                    buffers.cells
                )
            if buffers.meta[used] < Int32(state.column + take) { buffers.meta[used] = Int32(state.column + take) }
            state.lastPrinted = UInt32(text[index + take - 1])
            state.lastHead = (state.row, state.column + take - 1)
            state.joinable = true
            markDirty(physical, &state, buffers)
            index += take
            state.column += take
            if state.column >= state.columns {
                state.column = state.columns - 1
                state.pendingWrap = true
            }
        }
        return index
    }

    /// Writes the text from `start` on cells past what the row holds, up to `room` of them or its next line end, in one pass (no wide character to
    /// cut there). At least one: the text at `start` is printable.
    /// - Returns: how many.
    @inline(__always) private static func fill(
        _ text: Span<UInt8>,
        from start: Int,
        room: Int,
        at cell: Int,
        pen: UInt16,
        _ cells: UnsafeMutableBufferPointer<Cell>
    ) -> Int {
        var offset = 0
        while offset < room {
            let byte = text[start + offset]
            if byte < 0x20 { break }
            cells[cell + offset] = Cell(scalar: UInt32(byte), width: .narrow, style: pen)
            offset += 1
        }
        return offset
    }

    /// Writes the text from `start` over what the row holds, up to `room` cells or its next line end: its extent first, for the wide characters it
    /// cuts at its two ends (`clearWideEdges`).
    /// - Returns: how many cells.
    private static func overwrite(
        _ text: Span<UInt8>,
        from start: Int,
        room: Int,
        row physical: Int,
        _ state: State,
        _ buffers: Buffers
    ) -> Int {
        var take = 1
        while take < room, text[start + take] >= 0x20 { take += 1 }
        let base = physical * state.columns
        let last = state.column + take - 1
        Screen.clearWideEdges(buffers.cells, base: base, from: state.column, to: last, columns: state.columns)
        return fill(text, from: start, room: take, at: base + state.column, pen: state.pen, buffers.cells)
    }

    /// `wrap`: the row is marked as continued on the next, and the cursor goes to the start of the next.
    private static func wrap(_ state: inout State, _ buffers: Buffers, history: inout Scrollback) {
        let wrapped = 2 * state.rows + Int(buffers.meta[state.row])
        if buffers.meta[wrapped] != 1 { buffers.meta[wrapped] = 1 }
        state.column = 0
        lineFeed(&state, buffers, history: &history)
    }

    /// `lineFeed` without the newline mode.
    private static func lineFeed(_ state: inout State, _ buffers: Buffers, history: inout Scrollback) {
        state.pendingWrap = false
        if state.row == state.bottom {
            scrollUp(&state, buffers, history: &history)
        } else if state.row < state.rows - 1 {
            state.row += 1
        }
    }

    /// `scrollUp` of the region by one line: the top line to the history when it is saved (`Screen.save`), the rows moved (`Grid.scrollOne`), the
    /// row that arrives blanked and marked.
    private static func scrollUp(_ state: inout State, _ buffers: Buffers, history: inout Scrollback) {
        let rows = state.rows
        let columns = state.columns
        if state.savesHistory {
            let top = Int(buffers.meta[0])
            let start = top * columns
            let line = UnsafeBufferPointer(rebasing: buffers.cells[start ..< start + Int(buffers.meta[rows + top])])
            history.push(cells: line, wrapped: buffers.meta[2 * rows + top] != 0)
        }
        let (physical, count) = Grid.scrollOne(
            buffers.meta,
            state.top ... state.bottom,
            up: true,
            blank: state.blank,
            rows: rows,
            columns: columns
        )
        let start = physical * columns
        for index in start ..< start + count { buffers.cells[index] = state.blank }
        markDirty(physical, &state, buffers)
    }

    @inline(__always) private static func markDirty(_ physical: Int, _ state: inout State, _ buffers: Buffers) {
        if !buffers.dirty[physical] { buffers.dirty[physical] = true }
        state.marked = true
    }
}
