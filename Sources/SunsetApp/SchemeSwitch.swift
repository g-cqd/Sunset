import SunsetConfig
import SunsetMetrics
import SunsetShell
import SwiftUI

/// Above the look settings (design 0009): which scheme's look they edit, light or dark, the one on screen said; a preview
/// of it; what that means in a sentence; copying one scheme's look to the other and going back to the defaults.
struct SchemeSwitch: View {
    @Bindable var content: SettingsContent
    let config: any SettingsStore
    let editing: SchemeEditing
    let layout: LayoutMetrics

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.s) {
            HStack {
                Picker("Look", selection: selection) {
                    ForEach(SchemeEditing.allCases) { scheme in
                        Label(label(scheme), systemImage: scheme.symbol).tag(scheme)
                    }
                }
                .pickerStyle(.segmented)
                .fixedSize()
                Spacer()
                actions
            }
            SchemePreview(look: look, light: editing.isLight, layout: layout)
            Text(note).font(Design.Text.detail).foregroundStyle(.secondary)
        }
    }

    /// "Light" or "Dark", and which one Sunset shows now.
    private func label(_ scheme: SchemeEditing) -> String {
        scheme.isLight == AppConfiguration.shared.isLight ? "\(scheme.title) (now)" : scheme.title
    }

    private var note: String {
        let other = editing.isLight ? "dark" : "light"
        return "The settings marked with a \(editing.isLight ? "sun" : "moon") are used while Sunset is "
            + "\(editing.title.lowercased()). Each starts at the system's default: change any, and Default puts it back. "
            + "The \(other) look keeps its own."
    }

    private var selection: Binding<SchemeEditing> {
        Binding(get: { editing }, set: { content.editing = $0 })
    }

    private var look: Configuration {
        editing.isLight ? config.configuration.inLight() : config.configuration
    }

    private var actions: some View {
        Menu {
            Button("Copy Dark Look to Light") { config.update { $0.copyLooks(toLight: true) } }
            Button("Copy Light Look to Dark") { config.update { $0.copyLooks(toLight: false) } }
            Divider()
            Button("Light Look to Defaults") { config.update { $0.resetLooks(light: true) } }
            Button("Dark Look to Defaults") { config.update { $0.resetLooks(light: false) } }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .fixedSize()
        .accessibilityLabel("Light and dark looks")
    }
}
