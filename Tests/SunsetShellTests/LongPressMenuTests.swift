import CoreGraphics
import Foundation
import Testing

@testable import SunsetShellModel

/// A long press or a deep press opens the menu a right click would (the owner's note n112): held half a second without
/// moving more than a few points; a drag, a short click, or a press already ended does not.
@Suite("Long press opens the menu")
struct LongPressMenuTests {
    @Test func `held still half a second: the menu, once`() {
        var press = LongPress(at: CGPoint(x: 10, y: 10), time: .seconds(1))
        let early = press.isDue(at: .milliseconds(1_400), pointer: CGPoint(x: 10, y: 10))
        press.moved(to: CGPoint(x: 12, y: 13))
        let held = press.isDue(at: .milliseconds(1_500), pointer: CGPoint(x: 12, y: 13))
        let again = press.isDue(at: .milliseconds(1_600), pointer: CGPoint(x: 12, y: 13))
        #expect(!early)
        #expect(held, "a hand's tremble is still")
        #expect(!again, "once")
    }

    @Test func `a drag, a release or a deep press first: no long press`() {
        var dragged = LongPress(at: .zero, time: .zero)
        dragged.moved(to: CGPoint(x: 8, y: 0))
        let afterDrag = dragged.isDue(at: .seconds(2), pointer: CGPoint(x: 8, y: 0))
        var released = LongPress(at: .zero, time: .zero)
        released.end()
        let afterRelease = released.isDue(at: .seconds(2), pointer: .zero)
        var deep = LongPress(at: .zero, time: .zero)
        let first = deep.deepPressed(pointer: .zero)
        let second = deep.deepPressed(pointer: .zero)
        let afterDeep = deep.isDue(at: .seconds(2), pointer: .zero)
        #expect(!afterDrag && !afterRelease)
        #expect(first && !second && !afterDeep, "one menu a press")
    }

    /// A drag takes the moves in its own loop, unseen by the press: a tab or a field dragged longer than the hold, begun
    /// within the slop, opened its menu mid-drag, which ended the drag. Where the pointer is when the press falls due, or
    /// is pressed deep, says it moved.
    @Test func `a drag whose moves were not seen: the pointer, read when due, says it moved`() {
        var held = LongPress(at: CGPoint(x: 100, y: 100), time: .zero)
        held.moved(to: CGPoint(x: 103, y: 100))
        let dueMidDrag = held.isDue(at: .seconds(1), pointer: CGPoint(x: 100, y: 160))
        var deep = LongPress(at: CGPoint(x: 100, y: 100), time: .zero)
        let deepMidDrag = deep.deepPressed(pointer: CGPoint(x: 140, y: 100))
        #expect(!dueMidDrag, "the menu does not open under a drag")
        #expect(!deepMidDrag, "nor by a deep press once moved away")
    }
}
