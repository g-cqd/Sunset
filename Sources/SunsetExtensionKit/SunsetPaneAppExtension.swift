public import ExtensionFoundation
public import ExtensionKit

/// Base protocol for Sunset UI extensions.
///
/// Explicitly binds `Configuration == AppExtensionSceneConfiguration` so `ExtensionKit`'s `AppExtension.main()`
/// UI entry point is always selected (preventing the macOS 26 error-14 opaque `some AppExtensionConfiguration` trap).
public protocol SunsetPaneAppExtension: AppExtension where Configuration == AppExtensionSceneConfiguration {
    /// Static manifest describing pane kinds, settings, commands, file handlers, and requested scopes.
    static var manifest: SunsetExtensionManifest { get }
}
