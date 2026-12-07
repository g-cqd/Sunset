import AppKit
package import Foundation
import MarkdownLookKit
import SunsetDocuments
import SunsetShell
import UniformTypeIdentifiers

/// Export…: a copy of the document as a file of the person's, wherever they choose. A document kept in Sunset could not
/// leave it but all together from Settings (the owner, 2026-12-07); a file's copy goes elsewhere too. The document stays
/// where it is, edits not yet saved included in the copy.
extension DocumentContent {
    /// What the copy is named at first: the document's title, with its kind's extension.
    package var exportName: String {
        guard case .file = document.place else { return DocumentTitle.fileName(document.title, kind: document.kind) }
        return document.title
    }

    /// Writes the document's text, as it is now, to `url`.
    package func export(to url: URL) throws {
        try Data(document.source.text.utf8).write(to: url, options: .atomic)
    }

    /// Asks where to put the copy, then writes it there.
    package func exportWithPanel() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = exportName
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        if let type = UTType(filenameExtension: (exportName as NSString).pathExtension) {
            panel.allowedContentTypes = [type]
            panel.allowsOtherFileTypes = true
        }
        panel.begin { [weak self] answer in
            guard answer == .OK, let url = panel.url, let self else { return }
            do {
                try export(to: url)
                Feedback.give(.done("Exported \(url.lastPathComponent)"))
            } catch {
                Feedback.give(.blocked("Could not export: \(error.localizedDescription)"))
            }
        }
    }
}
