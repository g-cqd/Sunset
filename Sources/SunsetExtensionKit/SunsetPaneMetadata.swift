public struct SunsetPaneMetadata: Codable, Equatable, Sendable {
    public var title: String
    public var detail: String?
    public var symbol: String
    public var progress: Double?
    public var isEdited: Bool
    public var closeWarning: String?
    public var searchTerms: [String]
    public var activeDirectory: String?

    public init(
        title: String,
        detail: String? = nil,
        symbol: String = "puzzlepiece.extension",
        progress: Double? = nil,
        isEdited: Bool = false,
        closeWarning: String? = nil,
        searchTerms: [String] = [],
        activeDirectory: String? = nil
    ) {
        self.title = title
        self.detail = detail
        self.symbol = symbol
        self.progress = progress
        self.isEdited = isEdited
        self.closeWarning = closeWarning
        self.searchTerms = searchTerms
        self.activeDirectory = activeDirectory
    }
}
