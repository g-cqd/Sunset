internal import AemiMarkdown
internal import MarkdownLookKit

/// What a document that lives in Sunset is called (from its content, no name of its own to manage): its first heading for
/// Markdown (extracted by `AemiMarkdown`'s parser so front matter and fenced `# comments` are never mistaken for headings),
/// else its first line with something on it, else "Untitled".
public enum DocumentTitle {
    /// Characters kept of a long first line.
    public static let limit = 80
    public static let untitled = "Untitled"

    /// - Complexity: O(the text up to its first heading), at most the whole text.
    public static func of(_ text: String, kind: DocumentKind) -> String {
        if kind == .markdown {
            let doc = MarkdownParser.parse(Array(text.utf8), extensions: MarkdownLook.extensions)
            if let heading = doc.firstHeadingText, !heading.isEmpty {
                return cut(heading)
            }
        }
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let trimmed = clean(line)
            if !trimmed.isEmpty { return cut(String(trimmed)) }
        }
        return untitled
    }

    /// The name of the document's file when it leaves the store (the Trash, a file of the person's): what a file name cannot
    /// hold is replaced.
    public static func fileName(_ title: String, kind: DocumentKind) -> String {
        let safe = String(title.map { "/:".contains($0) ? "-" : $0 })
        return (safe.isEmpty ? untitled : safe) + "." + kind.fileExtension
    }

    private static func clean(_ line: Substring) -> Substring {
        var line = line.drop { $0.isWhitespace }
        while let last = line.last, last.isWhitespace { line.removeLast() }
        return line
    }

    private static func cut(_ title: String) -> String {
        title.count > limit ? String(title.prefix(limit)) : title
    }
}
