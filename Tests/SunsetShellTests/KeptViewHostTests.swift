import AppKit
import Testing

@testable import SunsetShell

/// A view that outlives SwiftUI's views of it (a file viewer's PDF, picture or player): each pane that shows it holds the
/// same view, so a tab hidden and shown again finds it as it left it, never made and loaded again.
@MainActor @Suite("A kept view, across the hosts that show it")
struct KeptViewHostTests {
    static let size = NSRect(x: 0, y: 0, width: 320, height: 200)

    @Test("A host shows the kept view at its own size, and lets it go without ending it")
    func takesAndLetsGo() {
        let kept = NSView()
        let host = KeptViewHost(kept: kept)
        host.frame = Self.size
        host.take()
        #expect(kept.superview === host)
        #expect(kept.frame == host.bounds)
        host.release()
        #expect(kept.superview == nil)
    }

    @Test("A host with no size yet leaves the view where it is, and takes it once it has one")
    func waitsForASize() {
        let kept = NSView()
        let host = KeptViewHost(kept: kept)
        host.take()
        #expect(kept.superview == nil)
        host.setFrameSize(Self.size.size)
        #expect(kept.superview === host)
        #expect(kept.frame == host.bounds)
    }

    @Test("The newest host has the view: an older one still there never takes it back, and going leaves it")
    func newestHostKeepsIt() {
        let kept = NSView()
        let older = KeptViewHost(kept: kept)
        older.frame = Self.size
        older.take()
        let newer = KeptViewHost(kept: kept)
        newer.frame = Self.size
        newer.take()
        #expect(kept.superview === newer)
        older.take()
        older.layout()
        #expect(kept.superview === newer)
        older.release()
        #expect(kept.superview === newer)
    }

    @Test("Shown again after it was let go, it is the same view in a new host")
    func sameViewShownAgain() {
        let kept = NSView()
        let first = KeptViewHost(kept: kept)
        first.frame = Self.size
        first.take()
        first.release()
        let again = KeptViewHost(kept: kept)
        again.frame = Self.size
        again.take()
        #expect(again.subviews.count == 1)
        #expect(again.subviews.first === kept)
    }
}
