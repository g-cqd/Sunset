package import AppKit
package import Foundation
internal import SunsetDocuments
internal import SunsetPane
package import SunsetShell

/// What a document pane does when asked: saving, the other view beside it, a link.
extension DocumentContent {
    /// The folder of the file: what its relative pictures and links are under. A stored document has none.
    package var base: URL? {
        guard case .file(let path) = document.place else { return nil }
        return URL(fileURLWithPath: (path as NSString).deletingLastPathComponent, isDirectory: true)
    }

    /// The file itself; a stored document has none.
    package var file: URL? {
        guard case .file(let path) = document.place else { return nil }
        return URL(fileURLWithPath: path)
    }

    /// Writes the document where it lives (Cmd-S). A failure is said in the pane and the edits stay. While a block changed
    /// here and on disk waits for an answer nothing is written: the first of them is shown instead.
    package func save() {
        do {
            try document.save()
            failure = nil
        } catch .conflicts {
            failure = nil
            if let first = document.conflicts.first { show(conflict: first.id) }
        } catch {
            failure = error.sentence
        }
    }

    /// The other view of this document in a new pane beside this one (Cmd-Option-E): the same text, so they follow each other.
    package func showBeside() {
        guard canRender else { return }
        onOpen(
            .document(
                DocumentContent(document: documents.open(document.place), mode: mode.other, documents: documents)
            ),
            .beside
        )
    }

    /// A link of the page was followed: where the keys held say, else where `documents.linksOpen` says; never in this pane.
    package func open(link url: URL, modifiers: NSEvent.ModifierFlags = NSApp?.currentEvent?.modifierFlags ?? []) {
        open(link: url, in: LinkPlace(modifiers: modifiers, besideByDefault: documents.look.linksBeside))
    }

    /// A link of the page opened where its menu said.
    /// - Parameters:
    ///   - url: where the link leads: a web address, or a file of this Mac.
    ///   - place: where it opens.
    package func open(link url: URL, in place: LinkPlace) {
        guard url.isFileURL else {
            let scheme = url.scheme?.lowercased()
            if scheme == "http" || scheme == "https" {
                return onOpen(.web(url), place)
            }
            // Only forward safe external link schemes to Launch Services; reject arbitrary
            // URL handlers (`ssh:`, `smb:`, `javascript:`, custom app schemes) from documents (CWE-284).
            if let scheme, Self.safeSystemSchemes.contains(scheme) {
                return onOpen(.system(url), place)
            }
            return
        }
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), !isFolder.boolValue else {
            // A macOS `.app` bundle (or other package bundle) is a directory on disk — never launch it
            // via `NSWorkspace.shared.open` from a document link (CWE-78). Only plain directories go to Finder.
            if isFolder.boolValue, !Self.isBundleOrPackage(url) {
                return onOpen(.system(url), place)
            }
            return isFolder.boolValue ? () : openDocument(at: url.path, place: place)
        }
        openDocument(at: url.path, place: place)
    }

    private static let safeSystemSchemes: Set<String> = ["mailto", "tel"]

    private static func isBundleOrPackage(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        if ["app", "pkg", "mpkg", "prefpane", "workflow", "action", "plugin", "bundle", "kext", "xpc"].contains(ext) {
            return true
        }
        let values = try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.isPackageKey, .isApplicationKey])
        return values?.isApplication == true || values?.isPackage == true
    }

    private func openDocument(at path: String, place: LinkPlace) {
        onOpen(
            .document(DocumentContent(document: documents.open(.file(path)), mode: nil, documents: documents)),
            place
        )
    }
}

extension DocumentContent {
    /// The file URL on disk when this document is an external file (outside Sunset's internal store); nil for stored
    /// documents (t365, t366).
    package var externalFileURL: URL? {
        guard case .file(let path) = document.place else { return nil }
        return URL(fileURLWithPath: path)
    }

    /// Reveals the external file in Finder (t365).
    package func revealInFinder() {
        guard let url = externalFileURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// What a document adds to its tab's menu: the other view in place and beside (for rendered documents), Reveal in
    /// Finder when opened from disk (t365), and Export… for a copy anywhere.
    package var menuActions: [PaneMenuAction] {
        var actions: [PaneMenuAction] = []
        if canRender {
            let rendered = mode == .rendered
            actions += [
                PaneMenuAction(rendered ? "Show Source" : "Show Rendered") { [weak self] in self?.toggleMode() }
                    .symbol(rendered ? "chevron.left.forwardslash.chevron.right" : "doc.richtext"),
                PaneMenuAction(rendered ? "Show Source Beside" : "Show Rendering Beside") { [weak self] in
                    self?.showBeside()
                }
                .symbol("rectangle.split.2x1")
            ]
        }
        if externalFileURL != nil {
            actions.append(
                PaneMenuAction("Reveal in Finder") { [weak self] in self?.revealInFinder() }
                    .symbol("finder")
            )
        }
        // A copy anywhere: a document kept in Sunset had no way out but all of them together, from Settings.
        actions.append(
            PaneMenuAction("Export\u{2026}") { [weak self] in self?.exportWithPanel() }
                .symbol("square.and.arrow.up.on.square")
        )
        return actions
    }
}
