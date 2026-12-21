import ExtensionFoundation
import SunsetApp
import SunsetExtensionKit
import SwiftUI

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

// The app itself is the library target SunsetApp: this starts it, as the `sunset-app` executable of the package (tests, benchmarks,
// axdrive) and as Sunset.app (built by Xcode from project.yml, which compiles this same file).
SunsetApp.pointAtBundledWebKit()
SunsetApp.main()
