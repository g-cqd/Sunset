extension VTParser {
    /// The scalar of a whole sequence ending before `next`: printed alone, or the first of a run when another whole sequence follows.
    /// - Returns: the index of the next byte to read.
    @inline(__always) mutating func printWhole<Sink: VTSink>(
        _ scalar: Unicode.Scalar,
        next: Int,
        in input: Span<UInt8>,
        into sink: inout Sink
    ) -> Int {
        guard scalarRunPath, next < input.count, input[next] >= 0xC2 else {
            sink.print(scalar)
            return next
        }
        return printScalarRun(scalar, from: next, in: input, into: &sink)
    }

    /// Non-ASCII text: `first`, the scalar of the whole sequence that ended just before `start`, and every whole sequence that follows it, handed to
    /// the sink as runs (`printScalars`) rather than one at a time, so that a sink writes a row of them at once. The run ends at the first byte that
    /// is not the lead of a whole, valid sequence (ASCII, a control, a C1 control, a sequence cut short), which `parse` then reads as before.
    /// - Returns: the index of that byte.
    mutating func printScalarRun<Sink: VTSink>(
        _ first: Unicode.Scalar,
        from start: Int,
        in input: Span<UInt8>,
        into sink: inout Sink
    ) -> Int {
        // At most 64 at a time, on the stack.
        var run = InlineArray<64, Unicode.Scalar>(repeating: "\u{0}")
        run[0] = first
        var filled = 1
        var index = start
        while index < input.count, input[index] >= 0xC2, let (scalar, length) = wholeScalar(in: input, at: index) {
            if filled == run.count {
                sink.printScalars(run.span)
                filled = 0
            }
            run[filled] = scalar
            filled += 1
            index += length
        }
        sink.printScalars(run.span.extracting(0 ..< filled))
        return index
    }
}
