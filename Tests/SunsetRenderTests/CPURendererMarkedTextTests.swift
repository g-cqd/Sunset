import SunsetCore
import Testing

@testable import SunsetRender

/// Regression tests proving uncommitted dead-key accents and IME preedit text render inline
/// at the cursor with a subtle highlight background + underline, clamp at the right edge,
/// redraw cleanly when cleared/committed, and record identical ops for the Metal backend.
@Suite("CPURenderer marked text (dead keys and IME preedit)")
struct CPURendererMarkedTextTests {
    @Test func `dead-key accent renders at cursor with highlight and underline, then clears on commit`() {
        var rig = CPURendererRig(10, 4)
        rig.frame("ab", cursorVisible: false)
        let bg = rig.terminal.screen.palette.background
        let fg = rig.terminal.screen.palette.foreground
        let expectedHighlight = CPURenderer.markedBackground(background: bg, foreground: fg)
        let expectedUnderline = rig.terminal.screen.palette.cursor

        // Baseline cell at cursor (row 0, col 2) is plain background.
        #expect(rig.pixel(row: 0, column: 2, x: 0, y: 0) == bg)

        // Dead key Option-E sets marked text "´" at col 2.
        rig.renderer.render(
            rig.terminal.screen,
            into: &rig.surface,
            cursorVisible: true,
            view: FrameView(markedText: MarkedText(text: "´", selectedRange: 0 ..< 1))
        )
        #expect(rig.pixel(row: 0, column: 2, x: 0, y: 0) == expectedHighlight)
        // Glyph is drawn inside the cell (BoxGlyphSource uses (2,2) as a partial-coverage scalar marker, (3,2) is 100%).
        #expect(rig.pixel(row: 0, column: 2, x: 3, y: 2) == fg)
        #expect(rig.pixel(row: 0, column: 2, x: 0, y: rig.renderer.metrics.underlineY) == expectedUnderline)
        // Adjacent cell (col 3) stays untouched.
        #expect(rig.pixel(row: 0, column: 3, x: 0, y: 0) == bg)

        // Clearing marked text restores the underlying cell background without a full redraw.
        rig.renderer.render(
            rig.terminal.screen,
            into: &rig.surface,
            cursorVisible: false,
            view: FrameView(markedText: nil)
        )
        #expect(rig.pixel(row: 0, column: 2, x: 0, y: 0) == bg)
        #expect(rig.pixel(row: 0, column: 2, x: 0, y: rig.renderer.metrics.underlineY) == bg)
    }

    @Test func `marked text clamps left at the right edge of the terminal so accents never clip offscreen`() {
        #expect(MarkedText.markedTextStartColumn(cursorColumn: 9, preeditWidth: 1, gridColumns: 10) == 9)
        #expect(MarkedText.markedTextStartColumn(cursorColumn: 9, preeditWidth: 2, gridColumns: 10) == 8)
        #expect(MarkedText.markedTextStartColumn(cursorColumn: 9, preeditWidth: 3, gridColumns: 10) == 7)
        #expect(MarkedText.markedTextStartColumn(cursorColumn: 4, preeditWidth: 12, gridColumns: 10) == 0)

        var rig = CPURendererRig(6, 2)
        rig.frame("12345", cursorVisible: false)  // cursor at col 5 (rightmost cell)
        let bg = rig.terminal.screen.palette.background
        let fg = rig.terminal.screen.palette.foreground
        let expectedHighlight = CPURenderer.markedBackground(background: bg, foreground: fg)

        rig.renderer.render(
            rig.terminal.screen,
            into: &rig.surface,
            cursorVisible: true,
            view: FrameView(markedText: MarkedText(text: "ab", selectedRange: 0 ..< 2))
        )
        // 2-cell preedit at col 5 of 6 shifts left to cols 4..5 so both cells render visibly.
        #expect(rig.pixel(row: 0, column: 4, x: 0, y: 0) == expectedHighlight)
        #expect(rig.pixel(row: 0, column: 5, x: 0, y: 0) == expectedHighlight)
    }

    @Test func `recorded DrawFrame for Metal matches CPURenderer pixel-for-pixel with marked text`() {
        var cpuRig = CPURendererRig(8, 3)
        cpuRig.frame("hi", cursorVisible: false)
        let view = FrameView(markedText: MarkedText(text: "^", selectedRange: 0 ..< 1))
        cpuRig.renderer.render(cpuRig.terminal.screen, into: &cpuRig.surface, cursorVisible: true, view: view)

        var recordedRig = CPURendererRig(8, 3)
        recordedRig.frame("hi", cursorVisible: false)
        let frame = recordedRig.renderer.record(
            recordedRig.terminal.screen,
            width: recordedRig.surface.width,
            height: recordedRig.surface.height,
            cursorVisible: true,
            view: view
        )
        #expect(frame.changedPixelRows != nil)
        frame.replay(onto: &recordedRig.surface)
        #expect(recordedRig.surface.pixels == cpuRig.surface.pixels)
    }
}
