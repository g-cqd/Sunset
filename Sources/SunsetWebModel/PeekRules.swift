package import CoreGraphics
package import Foundation

/// What decides and shapes a peek over a kept page (`docs/design/0010-peek-overlay.md`).
package enum PeekRules {
    /// Whether a click from the kept page at `page` on a link to `target`, opened in the page itself, peeks: a page of
    /// another site, by registrable domain (`registrable`: the public suffix list's), so a subdomain of the page's own
    /// site does not.
    package static func peeks(from page: URL?, to target: URL?, registrable: (String) -> String?) -> Bool {
        guard let from = site(page, registrable), let to = site(target, registrable) else { return false }
        return from != to
    }

    /// The site of a web address: its registrable domain, else its host; nil for anything but http and https.
    private static func site(_ url: URL?, _ registrable: (String) -> String?) -> String? {
        guard let url, ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
            let host = url.host()?.lowercased(), !host.isEmpty
        else { return nil }
        return registrable(host) ?? host
    }

    /// The margin around the card: 6% of the pane's shorter side, 24 to 64 points.
    package static func margin(for size: CGSize) -> CGFloat {
        min(max(min(size.width, size.height) * 0.06, 24), 64)
    }

    /// How far the card follows a swipe of `distance` points: less and less the further it goes.
    package static func followed(_ distance: CGFloat, scale: CGFloat = 120) -> CGFloat {
        distance <= 0 ? 0 : scale * log(1 + distance / scale)
    }

    /// Whether a swipe let go at `progress` (0 to 1 of the gesture) closes the peek.
    package static func closes(atProgress progress: Double) -> Bool {
        progress >= 0.35
    }
}
