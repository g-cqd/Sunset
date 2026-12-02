import AemiColor
import AemiFX
import Testing

@testable import SunsetShell

/// Text over a see-through background takes the ink that reads on what is behind it (t439): dark over light, light over
/// dark, around WCAG's crossover, with a dead band so that it does not flicker.
@MainActor @Suite("Ink from the backdrop")
struct BackdropInkTests {
    @Test func `the switch is where dark and light text read alike, with a dead band around it`() {
        let bounds = BackdropInk.boundaries
        let middle = (bounds.lowerBound + bounds.upperBound) / 2
        #expect(abs(middle - 0.46) < 0.03, "WCAG's crossover, a luminance of about 0.179, is a luma of about 0.46")
        #expect(Ink.prefersDark(onLuminance: RGB.luminance(ofLuma: bounds.upperBound)))
        #expect(!Ink.prefersDark(onLuminance: RGB.luminance(ofLuma: bounds.lowerBound)))
        #expect(LumaLevel.after(nil, luma: 1, boundaries: bounds) == .light)
        #expect(LumaLevel.after(nil, luma: 0, boundaries: bounds) == .dark)
        #expect(LumaLevel.after(.dark, luma: middle, boundaries: bounds) == .dark, "inside the band, it stays")
        #expect(LumaLevel.after(.light, luma: middle, boundaries: bounds) == .light)
    }
}
