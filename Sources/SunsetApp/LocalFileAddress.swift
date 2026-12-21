import Foundation
import SunsetMarkdown
import SunsetPane
import SunsetShellModel

/// Address metadata for any local file shown in a pane — both looked-at media/PDFs (`FileViewContent`)
/// and file-backed documents (`DocumentContent`: HTML, SVG, Markdown, Mermaid, source text).
struct LocalFileAddress: Equatable {
    let identity: ObjectIdentifier
    let path: String
    let url: URL
    let symbol: String

    @MainActor static func from(_ content: (any PaneContent)?) -> Self? {
        if let file = content as? FileViewContent {
            return LocalFileAddress(
                identity: ObjectIdentifier(file),
                path: file.path,
                url: file.url,
                symbol: file.symbol
            )
        }
        if let doc = content as? DocumentContent, let url = doc.file {
            let symbol =
                switch doc.glyph {
                    case .symbol(let name): name
                    default: PaneDescriptor.documentSymbol
                }
            return LocalFileAddress(
                identity: ObjectIdentifier(doc),
                path: url.path,
                url: url,
                symbol: symbol
            )
        }
        return nil
    }
}
