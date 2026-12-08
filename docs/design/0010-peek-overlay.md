# Peek over a kept page

A link from a pinned or favourite page to another site opens over that page, in the same pane, instead of in a new tab or
window: a look at it that goes as easily as it came, or becomes a tab of Today when it is worth keeping.

## When it opens

- From a pinned or favourite page only (the kept pages: `SidebarPart.pinned`, `.favorites`); a page of Today keeps opening
  links as it does now.
- On a click on a link the page would open in itself, to another site than the kept page's own: by registrable domain
  (`example.com` for `mail.example.com`), so a subdomain of the page's own site does not peek.
- Not on a link that asks for a new tab (`target="_blank"`): it keeps opening a tab.
- Not on a click with a modifier: ⌘-click still opens a tab after, ⌥-click still downloads.
- Not when the page itself goes there without a click (a redirect, a script): the kept page goes as it does now.
- A link inside the peek opens in the peek, whatever its site: it is the peek's page that is browsed.
- Off with `web.peekFromKept` (on by default; Settings, Web: Peek from pinned and favorite pages); the window's peek of a link from another app (`web.peekLinks`) is a
  separate setting and unchanged.

## How it looks

- A card over the kept page's pane, the pane's whole width and height less a margin on each side (letterboxed: 6% of the
  pane's shorter side, at least 24 points and at most 64; the top margin holds the card's buttons): the kept
  page shows in the margin, blurred and dimmed with the address bar's backdrop material, so the card reads as above it.
- The card has the window's corner radius, concentric with the pane, and a shadow as a popover's.
- Above the card, in the margin: Close (×) on the leading side, Expand on the trailing side, the peek's address between them
  as the address bar shows a page's (its host first).
- The card fades and grows in from the link's place, and goes the way it came; with Reduce Motion, it fades.

## What it does

- Close, Escape, ⌘W, or a click in the margin closes the peek; the kept page is as it was, its scroll kept.
- Expand makes the peek a tab of Today, right after the selected tab of Today, shown, with its history (back goes where
  the peek went); the kept page stays as it was.
- ⌘L edits the peek's address; ⌘R reloads it; Find (⌘F) finds in it. What the address bar shows while a peek is open is
  the peek's.
- A swipe back with two fingers moves the card with the fingers, less and less the further it goes
  (`offset = k · log(1 + distance / k)`); past a threshold of distance or speed, it closes the peek when let go, else it
  goes back into place. With history of its own, the swipe goes back in the peek first, as a page's does.
- One peek at a time per pane: a second peek replaces the first.
- A peek is not kept by the session: quitting closes it. It is in History as any page.

## Built on

- The peek's page is a `WebContent` of the kept page's profile (private with a private window), made as a link's new tab's
  is (`WebOpening`), shown by the pane above the kept page's view.
- The swipe uses the gesture the web view already tracks for backing out of a tab a link opened (`SunsetWebView+BackOut`),
  extended with the card's offset while it is tracked.
- Expand moves the `WebContent` into a tab (`TabsModel.insertTab`), as a pop-up is moved into a Space's tabs.

## Decided (the owner, 2026-12-07)

1. A subdomain of the page's own site does not peek (registrable domain).
2. A link that asks for a new tab keeps opening one.
3. The margin is a share of the pane, bounded (above).
4. Expand puts the tab after the selected tab of Today.
