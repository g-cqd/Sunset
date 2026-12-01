internal import AemiJSON
package import Foundation

/// The suggestions of an engine's answer in the OpenSearch JSON format: `[query, [suggestion, …], …]`; nothing for anything else.
package enum OpenSearchSuggestions {
    package static func parse(_ data: Data, limit: Int = 8) -> [String] {
        guard let doc = try? AemiJSON.parse(data), doc.root.isArray, doc.root.count > 1 else { return [] }
        let list = doc.root[index: 1]
        guard list.isArray else { return [] }
        var out: [String] = []
        out.reserveCapacity(min(limit, list.count))
        for i in 0 ..< list.count where out.count < limit {
            if let s = list[index: i].string { out.append(s) }
        }
        return out
    }
}
