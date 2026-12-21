import ExtensionKit
import SwiftUI

/// Wraps Apple's `EXAppExtensionBrowserViewController` for approving/enabling third-party `.appex` extensions.
struct SystemExtensionBrowserView: NSViewControllerRepresentable {
    func makeNSViewController(context: Context) -> EXAppExtensionBrowserViewController {
        EXAppExtensionBrowserViewController()
    }

    func updateNSViewController(_ nsViewController: EXAppExtensionBrowserViewController, context: Context) {}
}
