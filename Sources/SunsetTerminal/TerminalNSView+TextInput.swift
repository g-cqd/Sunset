package import AppKit
import SunsetRender

/// The text input client: lets dead keys (Option-E, then E → é) and input methods compose before the characters
/// reach the program, rendering uncommitted marked text inline at the cursor cell with a subtle highlight and underline.
extension TerminalNSView: @preconcurrency NSTextInputClient {
    package func insertText(_ string: Any, replacementRange: NSRange) {
        markedText = NSAttributedString()
        markedSelectedRange = NSRange(location: 0, length: 0)
        model.setMarkedText(nil)
        let text = (string as? NSAttributedString)?.string ?? (string as? String) ?? ""
        if !text.isEmpty { model.send(.text(text)) }
    }

    package func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        let attributed = (string as? NSAttributedString) ?? NSAttributedString(string: (string as? String) ?? "")
        markedText = attributed
        let length = attributed.length
        let start = min(max(selectedRange.location, 0), length)
        let end = min(max(start + max(selectedRange.length, 0), start), length)
        markedSelectedRange = NSRange(location: start, length: end - start)
        if length > 0 {
            model.setMarkedText(MarkedText(text: attributed.string, selectedRange: start ..< end))
        } else {
            model.setMarkedText(nil)
        }
    }

    package func unmarkText() {
        markedText = NSAttributedString()
        markedSelectedRange = NSRange(location: 0, length: 0)
        model.setMarkedText(nil)
    }

    package func hasMarkedText() -> Bool {
        markedText.length > 0
    }

    package func markedRange() -> NSRange {
        markedText.length > 0
            ? NSRange(location: 0, length: markedText.length) : NSRange(location: NSNotFound, length: 0)
    }

    package func selectedRange() -> NSRange {
        markedText.length > 0 ? markedSelectedRange : NSRange(location: NSNotFound, length: 0)
    }

    package func validAttributedString(for string: NSAttributedString) -> NSAttributedString {
        string
    }

    package func validAttributesForMarkedText() -> [NSAttributedString.Key] {
        []
    }

    package func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?)
        -> NSAttributedString?
    {
        nil
    }

    package func characterIndex(for point: NSPoint) -> Int {
        0
    }

    /// Positions the macOS IME candidate/accent popup directly at the terminal's cursor cell.
    package func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        guard let window else { return .zero }
        let local = model.cursorRectInPoints() ?? NSRect(x: 0, y: 0, width: 1, height: 16)
        return window.convertToScreen(convert(local, to: nil))
    }

    package override func doCommand(by selector: Selector) {
        // Commands the text system derives from keys (deleteBackward and the like) were already sent as named keys.
    }
}
