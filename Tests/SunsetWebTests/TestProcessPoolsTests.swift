import Foundation
import Testing
import WebKit

@testable import SunsetWeb
@testable import SunsetWebModel

/// In a test process, a page's process pool outlives the page, so no pool is torn down after the CI runner's GPU
/// restarts (a trap in `WebProcessPool::~WebProcessPool` ended the whole test process on every main run).
@MainActor @Suite("A test process keeps its web views' process pools")
struct TestProcessPoolsTests {
    private let settings = WebSettings(applicationName: "Version/26.0 Safari/605.1.15")

    /// The pool of `view`, read without the deprecated property.
    private func pool(of configuration: WKWebViewConfiguration) -> AnyObject? {
        configuration.value(forKey: "processPool") as AnyObject?
    }

    @Test func `a page made in a test process has its pool kept after the page is gone`() throws {
        #expect(TestProcessPools.isTestProcess, "this runs in SwiftPM's test helper or xctest")
        var page: WebContent? = WebContent(url: nil, settings: settings)
        page?.setState(focused: true, visible: true)
        let view = try #require(page?.webView)
        let ownPool = try #require(pool(of: view.configuration))
        #expect(
            TestProcessPools.kept.contains { pool(of: $0) === ownPool },
            "the page's configuration, and so its pool, is kept"
        )
        page?.stop()
        page = nil
        #expect(TestProcessPools.kept.contains { pool(of: $0) === ownPool }, "and still kept once the page is gone")
    }

    @Test func `an extension controller's pages keep the pool they share`() throws {
        let configuration = WKWebExtensionController.Configuration.nonPersistent()
        ExtensionPageShim.install(on: configuration)
        let pages = try #require(configuration.webViewConfiguration)
        let shared = try #require(pool(of: pages))
        #expect(TestProcessPools.kept.contains { pool(of: $0) === shared })
    }
}
