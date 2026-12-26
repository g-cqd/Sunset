import Foundation
import SunsetAppCore
import SunsetPane
import SunsetShell
import SunsetShellModel
import SunsetWeb

extension CommandBarRows {
    struct CombinedSearch {
        let rows: [ChoiceRow]
        let typed: String
        let chip: SearchEngine?
        let input: WebInput?
    }

    /// Builds the direct typed rows (local file + search engine or address) and ranks them ahead of open tabs
    /// whenever the user has typed a query or picked an engine chip.
    @MainActor static func combineTypedAndOpen(
        _ bar: CommandBar,
        openRows: [ChoiceRow],
        tabs: TabsModel,
        settings: WebSettings
    ) -> CombinedSearch {
        let chip = bar.engine.flatMap { name in settings.engines.first { $0.name == name } }
        let typed = bar.query.trimmingCharacters(in: .whitespaces)
        let (web, documents) = (tabs.scopes.web, tabs.scopes.documents)
        let input: WebInput? =
            if !web { nil } else if let chip { typed.isEmpty ? nil : .search(chip, words: typed) } else {
                settings.input(typed)
            }
        let recall = chip.map { $0.keyword + " " + bar.query } ?? bar.query
        var directRows: [ChoiceRow] = []
        if documents, chip == nil, let path = TypedPath.file(typed) {
            directRows.append(DocumentRows.file(path, tabs: tabs))
        }
        if let input { directRows.append(Self.web(input, id: "typed", tabs: tabs, recall: recall)) }
        let leads = CommandBarOrdering.commandBarTypedLeadsTabs(
            hasNonEmptyQuery: typed.isEmpty ? 0 : 1,
            hasTypedAction: directRows.isEmpty ? 0 : 1,
            hasEngineChip: chip == nil ? 0 : 1
        )
        let rows = leads ? directRows + openRows : openRows + directRows
        return CombinedSearch(rows: rows, typed: typed, chip: chip, input: input)
    }
}
