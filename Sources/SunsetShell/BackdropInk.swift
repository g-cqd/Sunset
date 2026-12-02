import AemiColor
import AemiFX
package import SwiftUI

/// Text that takes its ink from what is really behind it (t439): a reader of the backdrop's luma (AemiSDR's
/// `BackdropLumaView`, ADR-0010) under the content, and the content in the light scheme (dark text) over a background
/// where dark text reads better (AemiColor's `Ink.prefersDark`), in the dark scheme otherwise. For text over a background
/// that lets the desktop or the windows behind show through; over an opaque one, the scheme is already right. Until a
/// reading comes (or with no private API), the scheme it had.
struct BackdropInk: ViewModifier {
    let enabled: Bool
    /// How a change of ink is drawn: the text's colours move from one to the other (n157); nil, at once.
    var animation: Animation?
    @Environment(\.colorScheme) private var inherited

    @State private var level: LumaLevel?

    func body(content: Content) -> some View {
        if enabled {
            content
                .environment(\.colorScheme, scheme)
                .animation(animation, value: level)
                .background { BackdropLumaReader(level: $level).allowsHitTesting(false) }
        } else {
            content
        }
    }

    private var scheme: ColorScheme {
        guard let level else { return inherited }
        return level == .light ? .light : .dark
    }

    /// Where dark and light text read alike, as a luma (gamma-encoded, as the reader gives it), and a dead band around it
    /// so that the ink does not flicker between the two: WCAG's crossover (a relative luminance of about 0.179).
    static let boundaries: ClosedRange<Double> = {
        let crossover = (0 ... 64).map { Double($0) / 64 }
            .first { Ink.prefersDark(onLuminance: RGB.luminance(ofLuma: $0)) }
        let middle = crossover ?? 0.5
        return (middle - 0.08) ... (middle + 0.08)
    }()
}
