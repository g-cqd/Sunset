import SunsetMetrics
import SunsetPane
import SunsetShellModel
import SwiftUI

/// A Space's colour, in the Space's editor, as Settings shows a look (design 0009): a Light | Dark switch, the colour of
/// that look; the light one is the dark one until it is changed, and Default puts it back.
struct SpaceTintPicker: View {
    @Binding var draft: SpaceDraft
    @State private var light = false

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.m) {
            Picker("Look", selection: $light) {
                Label("Light", systemImage: "sun.max").tag(true)
                Label("Dark", systemImage: "moon").tag(false)
            }
            .pickerStyle(.segmented)
            .fixedSize()
            if light {
                IconColourRow(color: lightColour)
                if draft.lightTint != nil {
                    Button("Same as Dark") { draft.lightTint = nil }.controlSize(.small)
                }
            } else {
                IconColourRow(color: $draft.tint)
            }
            Text("Colors the window while it shows this Space, in place of the tint.")
                .font(Design.Text.detail)
                .foregroundStyle(.secondary)
        }
        .padding(Design.Space.xl)
        .solidPopoverBackground()
    }

    /// The light colour: the dark one until it is changed here.
    private var lightColour: Binding<IconColor?> {
        Binding(
            get: { draft.lightTint ?? draft.tint },
            set: { draft.lightTint = $0 == draft.tint ? nil : $0 }
        )
    }
}
