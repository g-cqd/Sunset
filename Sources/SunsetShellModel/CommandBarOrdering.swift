// @dl:disable near-clone -- @Proof/@Spec formal contract attribute block shares macro syntax across verified kernels
internal import Contracts

/// Ranking policy for the command/address bar: ongoing typed search terms or addresses surface as the
/// primary search-engine/address trigger above matching open tabs, while an empty query keeps tabs first.
package enum CommandBarOrdering {
    /// Whether the direct typed action (search engine trigger, address, or file path) ranks ahead of matching tabs.
    @Proof(.realizes, .smt2("commandBarTypedLeadsTabs"))
    @Spec(
        requires: [
            "hasNonEmptyQuery >= 0", "hasNonEmptyQuery <= 1",
            "hasTypedAction >= 0", "hasTypedAction <= 1",
            "hasEngineChip >= 0", "hasEngineChip <= 1"
        ],
        ensures: [
            "implies(hasTypedAction == 0, !result)",
            "implies(hasNonEmptyQuery == 1 && hasTypedAction == 1, result)",
            "implies(hasEngineChip == 1 && hasTypedAction == 1, result)",
            "implies(hasNonEmptyQuery == 0 && hasEngineChip == 0, !result)"
        ]
    )
    package static func commandBarTypedLeadsTabs(
        hasNonEmptyQuery: Int,
        hasTypedAction: Int,
        hasEngineChip: Int
    ) -> Bool {
        guard hasTypedAction == 1 else { return false }
        return hasNonEmptyQuery == 1 || hasEngineChip == 1
    }
}
