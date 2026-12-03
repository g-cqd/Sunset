package import AppKit

/// Holds, in a pane, a view that outlives SwiftUI's views of it (`KeptView`): the pane's content keeps the view, each host
/// only shows it. A host takes the view once it has a size, at that size, and lets it go when its pane goes, leaving it
/// as it was. The newest host made for a view has it: an older one, still there for a moment (a tab put in another
/// window), never takes it back, as `WebViewHostView` does for a page.
package final class KeptViewHost: NSView {
    package let kept: NSView

    /// The newest host of each kept view.
    private static let owners = NSMapTable<NSView, KeptViewHost>.weakToWeakObjects()

    package init(kept: NSView) {
        self.kept = kept
        super.init(frame: .zero)
        Self.owners.setObject(self, forKey: kept)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    /// Whether this host is the view's: the newest made for it, or the only one left.
    private var ownsView: Bool {
        guard let owner = Self.owners.object(forKey: kept), owner !== self else {
            Self.owners.setObject(self, forKey: kept)
            return true
        }
        return false
    }

    override package func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        take()
    }

    override package func layout() {
        super.layout()
        take()
    }

    /// Takes the kept view at this host's size; with no size yet, or when a newer host has it, leaves it where it is.
    package func take() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        if kept.superview !== self {
            guard ownsView else { return }
            kept.removeFromSuperview()
            addSubview(kept)
        }
        kept.autoresizingMask = [.width, .height]
        if kept.frame != bounds { kept.frame = bounds }
    }

    /// The pane goes (its tab hidden, closed or moved): the view leaves this host, unless a newer one has it already.
    package func release() {
        guard kept.superview === self else { return }
        kept.removeFromSuperview()
    }
}
