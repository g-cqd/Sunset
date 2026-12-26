// @dl:disable near-clone -- @Proof/@Spec formal contract attribute block shares macro syntax across verified kernels
internal import Contracts

/// How far a window is scrolled back into the history, and the rules for keeping it there: it stays on the lines it shows while new ones arrive below
/// (including while a full scrollback buffer rolls and evicts old lines from the top), never goes past the history's ends, and returns to the live screen when asked.
public struct Viewport: Sendable, Equatable {
    /// Lines above the live screen the window shows (0: the live screen).
    public private(set) var scrolledBack = 0
    private var historyCount = 0
    private var totalHistoryLines = 0

    public init() {}

    public var isLive: Bool {
        scrolledBack == 0
    }

    /// The line (counted from the oldest of the history) the top row of the window shows.
    public var firstLine: Int {
        historyCount - scrolledBack
    }

    /// Next `scrolledBack` offset when total lines pushed to scrollback advances from `previousTotal` to `currentTotal`
    /// while `historyCount` lines remain retained. Keeps the viewport pinned both while scrollback grows and while it rolls
    /// at its capacity limit, always clamped to `0 ... historyCount`.
    @Proof(.realizes, .smt2("viewportFollowScrolledBack"))
    @Spec(
        requires: [
            "scrolledBack >= 0",
            "scrolledBack <= 10_000_000",
            "historyCount >= 0",
            "historyCount <= 10_000_000",
            "previousTotal >= 0",
            "previousTotal <= 100_000_000",
            "currentTotal >= 0",
            "currentTotal <= 100_000_000"
        ],
        ensures: [
            "result >= 0",
            "result <= historyCount",
            "implies(scrolledBack == 0, result == 0)",
            "implies(scrolledBack > 0 && currentTotal > previousTotal && scrolledBack + (currentTotal - previousTotal) <= historyCount, result == scrolledBack + (currentTotal - previousTotal))",
            "implies(scrolledBack > 0 && currentTotal <= previousTotal && scrolledBack <= historyCount, result == scrolledBack)"
        ]
    )
    public static func viewportFollowScrolledBack(
        scrolledBack: Int,
        historyCount: Int,
        previousTotal: Int,
        currentTotal: Int
    ) -> Int {
        guard scrolledBack > 0 else { return 0 }
        let added = currentTotal > previousTotal ? currentTotal - previousTotal : 0
        let shifted = scrolledBack + added
        return shifted < historyCount ? shifted : historyCount
    }

    /// Moves the window by `lines`: positive goes back into the history, negative toward the live screen.
    public mutating func scroll(by lines: Int) {
        scrolledBack = min(max(scrolledBack + lines, 0), historyCount)
    }

    /// Told the history's length (and cumulative evicted count when rolling at capacity) with each snapshot.
    /// A window scrolled back moves up with the lines it shows when new ones arrive below; one on the live screen stays there.
    public mutating func follow(historyCount count: Int, evicted: Int = 0) {
        let clampedCount = max(0, count)
        let currentTotal = max(0, evicted) + clampedCount
        scrolledBack = Self.viewportFollowScrolledBack(
            scrolledBack: scrolledBack,
            historyCount: clampedCount,
            previousTotal: totalHistoryLines,
            currentTotal: currentTotal
        )
        historyCount = clampedCount
        totalHistoryLines = currentTotal
    }

    /// Puts `line` (counted from the oldest of the history) at the top of the window, as far as the history goes; a line of the live screen shows that.
    public mutating func show(line: Int) {
        scrolledBack = min(max(historyCount - line, 0), historyCount)
    }

    public mutating func toLive() {
        scrolledBack = 0
    }
}
