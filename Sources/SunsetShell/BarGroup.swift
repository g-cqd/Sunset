import AemiSDR
import SwiftUI

/// The look of `View.barGroup(margin:top:)`.
struct BarGroup: ViewModifier {
    let margin: Double
    let top: Bool
    /// Its controls' height: the bar's, or a compact strip's.
    var control = Design.BarGroup.control
    @Environment(\.barBlur) private var choice
    @Environment(\.barGroupBlursBelow) private var blursBelow
    @Environment(\.barTint) private var tint
    @Environment(\.colorScheme) private var outer

    func body(content: Content) -> some View {
        let scheme = tint.resolved(in: outer)
        content
            // The controls' scheme set on them, inside the glass: set outside, the glass gave its content the window's.
            .environment(\.colorScheme, scheme)
            // Tinted to the controls' scheme, so that they read over any page (contrast).
            .background { Self.shape.fill(BarTint.fill(for: scheme).opacity(Design.Fill.barShade)) }
            .glassEffect(.regular, in: Self.shape)
            .environment(\.controlRadius, control / 2)
            .environment(\.controlHeight, control)
            .environment(\.controlPadding, Design.BarGroup.fieldPadding(control: control))
            .environment(\.inBarGroup, true)
            .background {
                if choice == .variable, !blursBelow {
                    GeometryReader { proxy in
                        BlurBackdropView(
                            Design.Blur.group(size: proxy.size, margin: margin, top: top),
                            sharesWindowCapture: Design.Blur.sharesWindowCapture
                        )
                    }
                    .padding(Self.outsets(margin: margin, top: top).negated)
                    .allowsHitTesting(false)
                }
            }
            .anchorPreference(key: BarGroupBlurs.Key.self, value: .bounds) { bounds in
                blursBelow ? [BarGroupBlurs.Entry(bounds: bounds, margin: margin, top: top)] : []
            }
    }

    /// A capsule, as the system's toolbar groups.
    static var shape: Capsule {
        Capsule()
    }

    /// How far a group's blur reaches past it on each side: `margin` to the container's edge, its fall away from it, its reach at
    /// both ends.
    static func outsets(margin: Double, top: Bool) -> EdgeInsets {
        let reach = Design.Blur.groupReach
        let fall = Design.Blur.groupFall
        return EdgeInsets(top: top ? margin : fall, leading: reach, bottom: top ? fall : margin, trailing: reach)
    }
}

extension EdgeInsets {
    fileprivate var negated: EdgeInsets {
        EdgeInsets(top: -top, leading: -leading, bottom: -bottom, trailing: -trailing)
    }
}
