package import CoreGraphics
package import SunsetCore
package import SunsetHost
package import SunsetRender
import SunsetRenderMac

extension TerminalModel {
    /// Keys, text and pastes go to the program one at a time, in the order they happened, encoded by the session for the modes it has *now*.
    package func send(_ event: InputEvent) {
        cursorPhase = true
        noteActivity()
        if case .mouse = event {} else { clearSelection() }
        if !viewport.isLive {
            viewport.toLive()
            requestFrame()
        }
        input.continuation.yield(event)
    }

    /// The pointer did something at a point of the surface (device pixels, from the top left). Motion within one cell is not repeated, as terminals do not.
    package func sendMouse(
        _ action: MouseEvent.Action,
        _ button: MouseEvent.Button,
        pixelX: Int,
        pixelY: Int,
        modifiers: InputModifiers
    ) {
        guard let metrics = renderer?.cellMetrics, let grid = currentGrid() else { return }
        let cell = metrics.cell(atPixelX: pixelX, pixelY: pixelY, columns: grid.columns, rows: grid.rows)
        if action == .motion {
            if let last = lastMotionCell, last == cell { return }
            lastMotionCell = cell
        } else {
            lastMotionCell = cell
        }
        let inGrid = metrics.gridPixel(x: pixelX, y: pixelY, columns: grid.columns, rows: grid.rows)
        input.continuation.yield(
            .mouse(
                MouseEvent(
                    action,
                    button,
                    column: cell.column,
                    row: cell.row,
                    modifiers: modifiers,
                    pixelX: inGrid.x,
                    pixelY: inGrid.y
                )
            )
        )
    }

    package static func forward(
        _ events: AsyncStream<InputEvent>,
        to session: TerminalSession,
        unclaimed: @MainActor (MouseEvent) -> Void
    ) async {
        for await event in events {
            switch event {
                case .key(let press): await session.send(press)
                case .text(let text): await session.send(text: text)
                case .paste(let text): await session.paste(text)
                case .mouse(let event): if await !session.send(event) { unclaimed(event) }
            }
        }
    }

    /// A mouse event the program did not ask for: the wheel scrolls the history.
    package func unclaimed(_ event: MouseEvent) {
        guard event.action == .press else { return }
        switch event.button {
            case .wheelUp: scroll(byLines: 1)
            case .wheelDown: scroll(byLines: -1)
            default: break
        }
    }

    /// Scrolls the window into the history (positive) or back toward the live screen.
    package func scroll(byLines lines: Int) {
        let before = viewport.scrolledBack
        viewport.scroll(by: lines)
        if viewport.scrolledBack != before { requestFrame() }
    }

    package func scroll(byPages pages: Int) {
        scroll(byLines: pages * max(1, (currentGrid()?.rows ?? 24) - 1))
    }

    /// Puts the previous or the next shell prompt (OSC 133) at the top of the window; past the last one is the live screen.
    package func jumpToPrompt(_ direction: PromptMark.Direction) {
        guard let screen = lastScreen else { return }
        let before = viewport.scrolledBack
        if let line = screen.promptLine(direction, from: viewport.firstLine) {
            viewport.show(line: line)
        } else if direction == .next {
            viewport.toLive()
        }
        if viewport.scrolledBack != before { requestFrame() }
    }

    package func scrollToLive() {
        guard !viewport.isLive else { return }
        viewport.toLive()
        requestFrame()
    }

    /// Updates uncommitted dead-key / IME composition text rendered inline at the cursor cell.
    package func setMarkedText(_ next: MarkedText?) {
        let normalized = next?.isEmpty == true ? nil : next
        if normalized != nil {
            cursorPhase = true
            noteActivity()
            if !viewport.isLive { viewport.toLive() }
        }
        guard markedText != normalized else { return }
        markedText = normalized
        requestFrame()
    }

    /// Cursor cell rectangle in view points (top-left origin matching `TerminalNSView.isFlipped`), or nil before layout.
    package func cursorRectInPoints() -> CGRect? {
        guard let metrics = renderer?.cellMetrics, let screen = lastScreen, scale > 0 else { return nil }
        let row = min(max(screen.cursorRow, 0), max(screen.rows - 1, 0))
        let col = min(max(screen.cursorColumn, 0), max(screen.columns - 1, 0))
        let x = Double(metrics.paddingX + col * metrics.cellWidth) / scale
        let y = Double(metrics.originY + row * metrics.cellHeight) / scale
        return CGRect(
            x: x,
            y: y,
            width: Double(metrics.cellWidth) / scale,
            height: Double(metrics.cellHeight) / scale
        )
    }
}
