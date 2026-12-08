import Foundation
import Testing

@testable import SunsetWebModel

/// A package naming its background both ways is installed unpacked, run as a page where the extension shim reaches: Privacy
/// Badger from the Chrome Web Store, whose service worker stopped on WebKit's gaps (2026-12-07). Any other package is kept as
/// it came.
@Suite("A package whose background can be a page")
struct ExtensionBackgroundPageTests {
    /// The files of `folder`, zipped as a store zips them.
    private static func zip(_ files: [String: String]) throws -> Data {
        let folder = URL(filePath: NSTemporaryDirectory()).appending(path: "bgpage-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appending(path: "src")
        for (name, text) in files {
            let target = source.appending(path: name)
            try FileManager.default.createDirectory(
                at: target.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data(text.utf8).write(to: target)
        }
        let archive = folder.appending(path: "package.zip")
        let ditto = Process()
        ditto.executableURL = URL(filePath: "/usr/bin/ditto")
        ditto.arguments = ["-c", "-k", source.path, archive.path]
        try ditto.run()
        ditto.waitUntilExit()
        return try Data(contentsOf: archive)
    }

    @Test func `both ways: unpacked, the service worker left out, the scripts and their type kept`() throws {
        let manifest = #"""
            {"manifest_version": 3, "name": "Both", "version": "1.0",
             "background": {"scripts": ["js/bg.js"], "service_worker": "js/bg.js", "type": "module"}}
            """#
        let files = try #require(
            try ExtensionPackage.asBackgroundPage(Self.zip(["manifest.json": manifest, "js/bg.js": "1"]))
        )
        #expect(files["js/bg.js"] == Data("1".utf8))
        let manifestData = try #require(files["manifest.json"])
        let rewritten = try #require(try JSONSerialization.jsonObject(with: manifestData) as? [String: Any])
        let background = try #require(rewritten["background"] as? [String: Any])
        #expect(background["service_worker"] == nil)
        #expect(background["scripts"] as? [String] == ["js/bg.js"])
        #expect(background["type"] as? String == "module")
        #expect(rewritten["name"] as? String == "Both")
    }

    @Test func `a worker only, or scripts only, is installed as it came`() throws {
        let worker = #"{"manifest_version": 3, "name": "W", "version": "1", "background": {"service_worker": "w.js"}}"#
        let scripts = #"{"manifest_version": 2, "name": "S", "version": "1", "background": {"scripts": ["s.js"]}}"#
        #expect(try ExtensionPackage.asBackgroundPage(Self.zip(["manifest.json": worker, "w.js": ""])) == nil)
        #expect(try ExtensionPackage.asBackgroundPage(Self.zip(["manifest.json": scripts, "s.js": ""])) == nil)
    }

    /// A package this reader cannot read is WebKit's to judge, as before the rewrite: installing the start of a zip, as the
    /// store's tests do, was refused (CI, 2026-12-08).
    @Test func `an archive this reader cannot read is installed as it came`() throws {
        #expect(try ExtensionPackage.asBackgroundPage(ExtensionPackageTests.zipStart) == nil)
        #expect(try ExtensionPackage.asBackgroundPage(Data("not a zip".utf8)) == nil)
    }

    @Test func `an entry outside the package's folder is refused`() {
        #expect(ExtensionPackage.isInside("js/bg.js"))
        #expect(ExtensionPackage.isInside("_locales/en/messages.json"))
        #expect(!ExtensionPackage.isInside("../outside.js"))
        #expect(!ExtensionPackage.isInside("js/../../outside.js"))
        #expect(!ExtensionPackage.isInside("/etc/hosts"))
        #expect(!ExtensionPackage.isInside("js\\..\\outside.js"))
        #expect(!ExtensionPackage.isInside(""))
    }

    @Test func `installed, it is a folder whose manifest has no worker`() throws {
        let root = URL(filePath: NSTemporaryDirectory()).appending(path: "bgstore-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let manifest = #"""
            {"manifest_version": 3, "name": "Both", "version": "1.0",
             "background": {"scripts": ["bg.js"], "service_worker": "bg.js"}}
            """#
        let package = root.appending(path: "both.zip")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Self.zip(["manifest.json": manifest, "bg.js": "1"]).write(to: package)
        var store = ExtensionStore(root: root.appending(path: "Extensions"), profile: nil)
        let entry = try store.install(from: package, name: "Both", granted: [])
        #expect(!entry.file.hasSuffix(".zip"))
        let stored = store.folder.appending(path: entry.file)
        let text = try String(contentsOf: stored.appending(path: "manifest.json"), encoding: .utf8)
        #expect(!text.contains("service_worker"))
        #expect(FileManager.default.fileExists(atPath: stored.appending(path: "bg.js").path))
    }
}
