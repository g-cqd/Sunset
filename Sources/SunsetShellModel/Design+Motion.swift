extension Design {
    /// How a control answers a press, and timing/geometry for spring-loaded Space drag edges.
    package enum Motion {
        /// A glyph button's size while pressed: it gives a little under the pointer.
        package static let pressedScale = 0.9
        /// How long a folder takes to fold or unfold, its rows sliding in or out: as `Fold`'s.
        package static let foldDuration = 0.15
        /// The strip at each side of the sidebar that switches to the adjacent Space when a dragged tab hovers over it (t457).
        package static let spaceDragEdge = 20.0
        /// How long a dragged tab hovers over a Space edge or Space icon before switching Spaces (t457).
        package static let spaceDragDwell = Duration.milliseconds(450)
        /// How long a dragged tab keeps hovering on the same edge before stepping to another adjacent Space (t457).
        package static let spaceDragRepeat = Duration.milliseconds(650)
    }
}
