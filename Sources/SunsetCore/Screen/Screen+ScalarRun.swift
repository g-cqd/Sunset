extension Screen {
    /// A run of non-ASCII scalars (letters with accents, CJK, emoji), written a row at a time as `putASCIIRun` writes ASCII: one pen, one dirty mark
    /// and one access to the cells for each row, where one at a time paid for each of them per scalar (and for two uniqueness checks of the cells).
    /// What `putScalar` does differently goes through it, one at a time: a scalar that can join the cell before it (a mark, a joiner, a selector, a
    /// regional indicator, an emoji modifier, a Hangul vowel or final), one of no width, a wide one in the last column, and anything in insert mode.
    mutating func putScalarRun(_ run: Span<Unicode.Scalar>) {
        var index = 0
        while index < run.count {
            let written = modes.insert ? 0 : putPlainScalars(run, from: index)
            if written == 0 {
                putScalar(run[index])
                index += 1
            } else {
                index += written
            }
        }
    }

    /// Writes the scalars of `run` from `start` that print alone, on the cursor's row, as far as the row goes.
    /// - Returns: how many; 0 when the first needs `putScalar`.
    private mutating func putPlainScalars(_ run: Span<Unicode.Scalar>, from start: Int) -> Int {
        let first = run[start]
        let firstWidth = ScalarWidth.of(first)
        guard !afterJoiner, Self.printsAlone(first, width: firstWidth) else { return 0 }
        if pendingWrap {
            pendingWrap = false
            if modes.autoWrap { wrap() }
        }
        // No room for both halves: `put` leaves the last cell blank and wraps.
        if firstWidth == 2, column == columns - 1 { return 0 }
        let id = currentPenID()
        let used = grid.usedCount(row: row)
        let base = grid.base(row)
        let columns = columns
        var column = column
        var index = start
        var head = column
        var last: UInt32 = 0
        grid.cells.withUnsafeMutableBufferPointer { cells in
            while index < run.count {
                let scalar = run[index]
                let width = index == start ? firstWidth : ScalarWidth.of(scalar)
                guard index == start || Self.printsAlone(scalar, width: width), column + width <= columns else { break }
                // Past what the row holds there is no wide character to cut (`clearWideEdges`, as one at a time does it).
                if column < used {
                    Self.clearWideEdges(cells, base: base, from: column, to: column + width - 1, columns: columns)
                }
                if width == 2 {
                    cells[base + column] = Cell(scalar: scalar.value, width: .wide, style: id)
                    cells[base + column + 1] = Cell(scalar: 0, width: .spacerTail, style: id)
                } else {
                    cells[base + column] = Cell(scalar: scalar.value, width: .narrow, style: id)
                }
                last = scalar.value
                head = column
                column += width
                index += 1
            }
        }
        grid.noteWritten(row: row, through: column - 1)
        lastPrinted = last
        lastHead = (row, head)
        joinable = true
        markDirty(row)
        self.column = column
        if column >= columns {
            self.column = columns - 1
            pendingWrap = true
        }
        return index - start
    }

    /// A scalar that takes cells of its own, one or two, and cannot join the cluster before it.
    @inline(__always) private static func printsAlone(_ scalar: Unicode.Scalar, width: Int) -> Bool {
        (width == 1 || width == 2) && !mayExtend(scalar, width: width)
    }

    /// `clearWideEdges` on the cells of a row (from `base`), within one access to them.
    @inline(__always) private static func clearWideEdges(
        _ cells: UnsafeMutableBufferPointer<Cell>,
        base: Int,
        from: Int,
        to: Int,
        columns: Int
    ) {
        if from > 0, cells[base + from].width == .spacerTail {
            cells[base + from - 1] = Cell(scalar: 0, width: .narrow, style: cells[base + from - 1].styleID)
        }
        if to < columns - 1, cells[base + to].width == .wide {
            cells[base + to + 1] = Cell(scalar: 0, width: .narrow, style: cells[base + to + 1].styleID)
        }
    }
}
