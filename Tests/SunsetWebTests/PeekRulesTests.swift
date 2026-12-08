import CoreGraphics
import Foundation
import SunsetWebModel
import Testing

/// When a link of a kept page peeks, and the peek's card (`docs/design/0010-peek-overlay.md`; the owner, 2026-12-07).
@Suite("What a peek over a kept page follows")
struct PeekRulesTests {
    private static func registrable(_ host: String) -> String? {
        let parts = host.split(separator: ".")
        return parts.count >= 2 ? parts.suffix(2).joined(separator: ".") : nil
    }

    @Test func `another site peeks; the page's own site and its subdomains do not`() {
        let page = URL(string: "https://mail.example.com/inbox")
        #expect(PeekRules.peeks(from: page, to: URL(string: "https://news.site.org/a"), registrable: Self.registrable))
        #expect(
            !PeekRules.peeks(from: page, to: URL(string: "https://docs.example.com/"), registrable: Self.registrable)
        )
        #expect(!PeekRules.peeks(from: page, to: URL(string: "https://example.com/x"), registrable: Self.registrable))
        #expect(!PeekRules.peeks(from: page, to: URL(string: "mailto:a@b.org"), registrable: Self.registrable))
        #expect(!PeekRules.peeks(from: nil, to: URL(string: "https://site.org"), registrable: Self.registrable))
    }

    @Test func `the margin is a share of the pane, bounded; the swipe follows less and less`() {
        #expect(PeekRules.margin(for: CGSize(width: 1200, height: 800)) == 48)
        #expect(PeekRules.margin(for: CGSize(width: 300, height: 200)) == 24)
        #expect(PeekRules.margin(for: CGSize(width: 4000, height: 3000)) == 64)
        #expect(PeekRules.followed(0) == 0)
        #expect(PeekRules.followed(600) < 600 && PeekRules.followed(600) > PeekRules.followed(300))
        #expect(PeekRules.followed(600) - PeekRules.followed(300) < PeekRules.followed(300))
    }
}
