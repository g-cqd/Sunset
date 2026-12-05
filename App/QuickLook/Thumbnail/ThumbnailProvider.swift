import CoreGraphics
import Foundation
import QuickLookThumbnailing
import SunsetQuickLookKit

/// Sunset's Quick Look thumbnail extension for Markdown and Mermaid files: delegates CoreText drawing to `MarkdownLookKit`.
final class ThumbnailProvider: QLThumbnailProvider {
    override func provideThumbnail(
        for request: QLFileThumbnailRequest,
        _ handler: @escaping (QLThumbnailReply?, (any Error)?) -> Void
    ) {
        let size = request.maximumSize
        let side = Swift.min(size.width, size.height)
        let page = CGSize(width: (side * 0.78).rounded(), height: side)
        let url = request.fileURL
        handler(
            QLThumbnailReply(contextSize: page) { context in
                QuickLookMarkdownSupport.drawThumbnail(for: url, in: context, size: page)
            },
            nil
        )
    }
}
