extension VTParser {
    /// Printable ASCII from `start`, and, when `lineRunPath`, the carriage returns and line feeds among it: to `printASCII` when there are none of
    /// them, else to `printLines` (lines of text in one call). It ends at the first other byte (another control, ESC, DEL, non-ASCII), which `parse`
    /// then reads as before.
    /// - Returns: the index of that byte.
    @inline(__always) func printText<Sink: VTSink>(from start: Int, in input: Span<UInt8>, into sink: inout Sink) -> Int
    {
        var end = start
        var lineEnds = false
        while true {
            // The text's own loop, as tight as it was before line ends joined it.
            while end < input.count, input[end] >= 0x20, input[end] < 0x7F { end += 1 }
            guard lineRunPath, end < input.count, input[end] == 0x0D || input[end] == 0x0A else { break }
            lineEnds = true
            end += 1
        }
        let text = input.extracting(start ..< end)
        if lineEnds { sink.printLines(text) } else { sink.printASCII(text) }
        return end
    }
}
