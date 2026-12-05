internal import AemiIO
internal import Foundation

/// Where the control socket is: in a folder only its user can enter, in the app's support folder (falling back to the
/// temporary directory if the support path exceeds `sockaddr_un.sun_path`).
public enum ControlPath {
    /// `~/Library/Application Support/Sunset/control.sock` (or temp fallback when > 103 UTF-8 bytes).
    public static var standard: String {
        let support =
            FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appending(path: "Library/Application Support")
        return ControlSocketPath.resolve(
            app: "Sunset",
            preferredDirectory: support.path(percentEncoded: false),
            fallbackDirectory: NSTemporaryDirectory()
        )
    }
}
