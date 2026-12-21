import ExtensionFoundation
import SunsetExtensionKit

extension AppExtensionPoint {
    /// Compiled directly into the Sunset app target so Xcode's `EX_ENABLE_EXTENSION_POINT_GENERATION` emits
    /// `Sunset.app/Contents/Extensions/Sunset.appexpt` declaring `studio.aemi.sunset(.dev).sunset-pane`.
    // @dw:disable unused-property -- discovered at compile time by EX_ENABLE_EXTENSION_POINT_GENERATION
    @Definition
    static var sunsetHostPanePoint: AppExtensionPoint {
        Name("sunset-pane")
        UserInterface(true)
        Scope(restriction: .none)
    }
}
