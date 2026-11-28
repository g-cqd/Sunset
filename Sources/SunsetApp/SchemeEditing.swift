/// Which scheme's look Settings edits (design 0009): the light one or the dark one. Each starts at macOS's defaults; a
/// change is that scheme's only.
enum SchemeEditing: String, CaseIterable, Identifiable {
    case light, dark

    var id: String {
        rawValue
    }

    var isLight: Bool {
        self == .light
    }

    var title: String {
        isLight ? "Light" : "Dark"
    }

    var symbol: String {
        isLight ? "sun.max" : "moon"
    }
}
