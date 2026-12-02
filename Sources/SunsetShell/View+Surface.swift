package import SwiftUI

extension View {
    /// Draws this view on a floating surface in `shape`, the way the window's `surfaceStyle` says, with the hairline and a shadow (design 0003 §6).
    package func surface<S: InsettableShape>(
        _ shape: S,
        shadow: Design.Shadow? = nil,
        shaded: Bool = false
    ) -> some View {
        modifier(SurfaceModifier(shape: shape, shadow: shadow, shaded: shaded))
    }

    /// Draws this view over an app-supplied backdrop (e.g. `SidebarBackdrop` matching the window's exact material,
    /// tint, and blur), clipped to `shape` with the standard hairline and shadow (t458).
    package func backdropSurface<S: InsettableShape, B: View>(
        _ shape: S,
        layout: ShellSettings.Layout,
        shadow: Design.Shadow? = .popover,
        @ViewBuilder backdrop: () -> B
    ) -> some View {
        background { backdrop().clipShape(shape) }
            .clipShape(shape)
            .overlay { shape.hairline(layout) }
            .shadow(
                color: .black.opacity(shadow?.opacity ?? 0),
                radius: shadow?.radius ?? 0,
                y: shadow?.y ?? 0
            )
    }
}
