internal import AemiText

/// A file dropped on the window. On a terminal its path is typed for the program there, as in every terminal; anywhere
/// else each file opens as a document, and a folder does nothing.
///
/// A dropped name is not the person's typing: it can come from an archive or a download. Inside single quotes a shell reads
/// nothing of it, but its line editor still acts on control characters (an interrupt ends the line, and what follows is
/// then typed as a command), so a name that holds one is never typed.
package enum FileDrop {
    package enum Outcome: Equatable, Sendable {
        /// Typed into the terminal, as a paste.
        case type(String)
        /// Opened as documents.
        case open([String])
        case nothing
    }

    /// What a drop of `paths` does.
    package static func outcome(of paths: [String], onTerminal: Bool, isFolder: (String) -> Bool) -> Outcome {
        if onTerminal { return typed(paths).map(Outcome.type) ?? .nothing }
        let files = paths.filter { !isFolder($0) }
        return files.isEmpty ? .nothing : .open(files)
    }

    /// The paths as a shell reads them, each followed by a space, via `AemiText.ShellQuoting`.
    package static func typed(_ paths: [String]) -> String? {
        ShellQuoting.join(paths).map { $0 + " " }
    }

    /// What a paste types: the copied files' paths as a drop types them; the text itself when no file was copied.
    package static func pasted(files: [String], text: String?) -> String? {
        files.isEmpty ? text : typed(files)
    }
}
