public struct SunsetPaneSummary: Codable, Equatable, Sendable {
    public var paneID: String
    public var spaceName: String
    public var kind: String
    public var title: String
    public var detail: String?
    public var directory: String?
    public var url: String?
    public var isSelected: Bool
    public var isPrivate: Bool

    public init(
        paneID: String,
        spaceName: String,
        kind: String,
        title: String,
        detail: String? = nil,
        directory: String? = nil,
        url: String? = nil,
        isSelected: Bool = false,
        isPrivate: Bool = false
    ) {
        self.paneID = paneID
        self.spaceName = spaceName
        self.kind = kind
        self.title = title
        self.detail = detail
        self.directory = directory
        self.url = url
        self.isSelected = isSelected
        self.isPrivate = isPrivate
    }
}
