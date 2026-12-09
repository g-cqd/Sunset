import Foundation
import WebKit

/// In a test process (debug or release), every web view's process pool lives as long as the process.
///
/// Each `WKWebViewConfiguration` comes with a pool of its own, freed with the last web content process of its views. On
/// the macos-26 CI runners the virtual GPU restarts under a run of web view tests, and a pool freed after that traps in
/// WebKit (`WebProcessPool::~WebProcessPool`, `MessageReceiverMap::invalidate`), which ends the whole test process
/// (SIGTRAP, seen on every main run from 2026-12-07). A pool that is never freed is never torn down: a view's
/// configuration, kept here, holds its pool. In the app itself, `isTestProcess` is false and nothing is kept.
@MainActor
enum TestProcessPools {
    /// Whether this process runs tests: SwiftPM's test helper, or `xctest`.
    static let isTestProcess = ["swiftpm-testing-helper", "xctest"]
        .contains(
            ProcessInfo.processInfo.processName
        )
    /// The configurations kept, each holding its views' pool.
    private(set) static var kept: [WKWebViewConfiguration] = []

    /// Keeps `configuration`'s pool for the life of a test process, as an extension controller's pages share it; does
    /// nothing elsewhere.
    static func keep(configuration: WKWebViewConfiguration) {
        if isTestProcess { kept.append(configuration) }
    }

    /// Keeps `view`'s pool for the life of a test process; does nothing elsewhere.
    /// - Returns: `view`.
    @discardableResult
    static func keep<View: WKWebView>(_ view: View) -> View {
        if isTestProcess { kept.append(view.configuration) }
        return view
    }
}
