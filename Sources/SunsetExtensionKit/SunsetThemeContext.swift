public struct SunsetThemeContext: Codable, Equatable, Sendable {
    public var isDark: Bool
    public var accent: SunsetRGBA
    public var surface: SunsetRGBA
    public var topInset: Double
    public var focused: Bool
    public var visible: Bool
    public var isPrivateWindow: Bool

    public init(
        isDark: Bool = true,
        accent: SunsetRGBA = SunsetRGBA(red: 0.95, green: 0.55, blue: 0.25),
        surface: SunsetRGBA = SunsetRGBA(red: 0.10, green: 0.10, blue: 0.11),
        topInset: Double = 0,
        focused: Bool = true,
        visible: Bool = true,
        isPrivateWindow: Bool = false
    ) {
        self.isDark = isDark
        self.accent = accent
        self.surface = surface
        self.topInset = topInset
        self.focused = focused
        self.visible = visible
        self.isPrivateWindow = isPrivateWindow
    }
}
