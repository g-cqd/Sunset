import Foundation
import QuickLookUI
import SunsetQuickLookKit
import UniformTypeIdentifiers

/// Sunset's Quick Look preview extension for Markdown and Mermaid files: delegates rendering to `MarkdownLookKit` using
/// Sunset's preferences domain (`studio.aemi.sunset.quicklook`). No network, no JavaScript.
final class PreviewProvider: QLPreviewProvider, QLPreviewingController {
    private static let preferencesDomain = "studio.aemi.sunset.quicklook"

    func providePreview(for request: QLFilePreviewRequest) async throws -> QLPreviewReply {
        let (title, page) = try QuickLookMarkdownSupport.previewHTML(
            for: request.fileURL,
            preferencesDomain: Self.preferencesDomain
        )
        let reply = QLPreviewReply(dataOfContentType: .html, contentSize: CGSize(width: 800, height: 800)) { reply in
            reply.stringEncoding = .utf8
            return Data(page.utf8)
        }
        reply.title = title
        return reply
    }
}
