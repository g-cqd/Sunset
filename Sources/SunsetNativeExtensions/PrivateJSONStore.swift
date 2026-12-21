internal import AemiJSON
internal import Foundation

/// Shared `0700`/`0600` atomic `AemiJSON` persistence helper for native extension state files.
enum PrivateJSONStore {
    static func load<T: Decodable>(_ type: T.Type, from fileURL: URL?) -> T? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        var decoder = AemiJSON.JSONDecoder()
        decoder.options = JSONParseOptions(duplicateKeys: .throwError)
        return try? decoder.decode(type, from: data)
    }

    static func save<T: Encodable>(_ value: T, to fileURL: URL?) {
        guard let fileURL else { return }
        let fm = FileManager.default
        let dir = fileURL.deletingLastPathComponent()
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        var encoder = AemiJSON.JSONEncoder()
        encoder.prettyPrinted = true
        encoder.options.keyOrder = .sorted
        guard let data = try? encoder.encode(value) else { return }
        let staging = dir.appendingPathComponent(".\(fileURL.lastPathComponent).\(UUID().uuidString).tmp")
        guard fm.createFile(atPath: staging.path, contents: data, attributes: [.posixPermissions: 0o600]) else {
            return
        }
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: staging.path)
        do {
            _ = try fm.replaceItemAt(fileURL, withItemAt: staging)
        } catch {
            try? fm.removeItem(at: staging)
        }
    }
}
