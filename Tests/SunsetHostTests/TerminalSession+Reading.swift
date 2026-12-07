import SunsetCore

@testable import SunsetHost

extension TerminalSession {
    /// Takes a snapshot, gives `body` what it needs of it, and hands the snapshot back before letting it go.
    ///
    /// A snapshot shares its cells with the live screen until one side changes them (copy on write). A test that read one
    /// and let it go while its program still wrote had the reader thread write those cells in place again, ordered after the
    /// read only by the reference count, which the thread sanitizer does not see: the nightly thread-sanitizer run reported
    /// each such test as a data race. Taking the session's lock while the snapshot is still held orders the read before any
    /// write after it, as the sanitizer sees; a write before then finds the cells shared and copies them.
    func reading<Result: Sendable>(_ body: @Sendable (Screen) -> Result) -> Result {
        let screen = takeSnapshot()
        let result = body(screen)
        // `status()` takes the session's lock; what it returns is not needed.
        withExtendedLifetime(screen) { _ = status() }
        return result
    }
}
