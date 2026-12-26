// @dl:disable near-clone -- @Proof/@Spec formal contract attribute block shares macro syntax across verified kernels
internal import Contracts
internal import TerminalKitText

/// Uncommitted dead-key or IME composition text (for example `´` after Option-E before typing `e` → `é`),
/// drawn inline at the cursor cell with a subtle highlight and underline until committed or cancelled.
public struct MarkedText: Sendable, Equatable {
    public var text: String
    /// UTF-16 selected range within `text`, as supplied by `NSTextInputClient.setMarkedText`.
    public var selectedRange: Range<Int>

    public init(text: String = "", selectedRange: Range<Int> = 0 ..< 0) {
        self.text = text
        self.selectedRange = selectedRange
    }

    public var isEmpty: Bool {
        text.isEmpty
    }

    /// Grapheme clusters of `text` paired with their terminal cell span (1 or 2; combining-only marks take 1 cell
    /// so dead-key accents are always visible).
    public var clusters: [(text: String, span: Int)] {
        text.map { character in
            let width = UnicodeWidth.displayWidth(of: character)
            return (String(character), width >= 2 ? 2 : 1)
        }
    }

    /// Column where the preedit overlay starts so it remains visible inside `0 ..< gridColumns` even at the right margin.
    @Proof(.realizes, .smt2("markedTextStartColumn"))
    @Spec(
        requires: [
            "cursorColumn >= 0",
            "preeditWidth >= 1",
            "gridColumns >= 1",
            "cursorColumn < gridColumns"
        ],
        ensures: [
            "result >= 0",
            "result < gridColumns",
            "result <= cursorColumn",
            "implies(preeditWidth <= gridColumns && cursorColumn <= gridColumns - preeditWidth, result == cursorColumn)",
            "implies(preeditWidth <= gridColumns && cursorColumn > gridColumns - preeditWidth, result == gridColumns - preeditWidth)",
            "implies(preeditWidth > gridColumns, result == 0)"
        ]
    )
    public static func markedTextStartColumn(cursorColumn: Int, preeditWidth: Int, gridColumns: Int) -> Int {
        guard preeditWidth <= gridColumns else { return 0 }
        let maxStart = gridColumns - preeditWidth
        return cursorColumn <= maxStart ? cursorColumn : maxStart
    }
}
