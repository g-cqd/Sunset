package import Foundation
internal import SunsetStorage

/// A package whose manifest names its background both ways (`background.scripts` for a background page, and
/// `background.service_worker`) is run as a page: WebKit takes the service worker, where the extension shim
/// (`ExtensionPageShim`) does not reach, and an extension that works around a browser's gaps there stopped before its first
/// answer (Privacy Badger from the Chrome Web Store: its popup drew nothing, 2026-12-07). Its author supports the page:
/// Firefox runs it so.
extension ExtensionPackage {
    /// The files to install in place of `zip`: unpacked, the manifest's `service_worker` left out, when the manifest
    /// names both; nil to install the zip as it is, also when this reader cannot read it. Refused when an entry would land
    /// outside the package's folder.
    package static func asBackgroundPage(_ zip: Data) throws(Refused) -> [String: Data]? {
        // One this reader cannot read is kept as it came: WebKit's loader is the judge of it, as before.
        guard let files = ZipReader.files(zip) else { return nil }
        guard let manifest = files["manifest.json"], let rewritten = pageManifest(manifest) else { return nil }
        for name in files.keys where !isInside(name) {
            throw Refused(reason: "an archive with a file outside its folder: \(name)")
        }
        var unpacked = files
        unpacked["manifest.json"] = rewritten
        return unpacked
    }

    /// `manifest` without `background.service_worker` (nor its `type`), when it names `background.scripts` too.
    package static func pageManifest(_ manifest: Data) -> Data? {
        guard var root = (try? JSONSerialization.jsonObject(with: manifest)) as? [String: Any],
            var background = root["background"] as? [String: Any],
            let scripts = background["scripts"] as? [Any], !scripts.isEmpty, background["service_worker"] != nil
        else { return nil }
        background["service_worker"] = nil
        // `type: module` stays: a background page's scripts load as modules then, as the worker's did.
        root["background"] = background
        return try? JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    }

    /// Whether a zip entry's name stays inside the folder it is unpacked to: relative, with no `..` part.
    package static func isInside(_ name: String) -> Bool {
        guard !name.isEmpty, !name.hasPrefix("/"), !name.hasPrefix("\\") else { return false }
        return !name.split(whereSeparator: { $0 == "/" || $0 == "\\" }).contains("..")
    }
}
