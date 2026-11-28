import SunsetConfig
import SunsetHelp
import SunsetShell
import SwiftUI

/// A look setting (design 0009): its value in the look Settings edits, marked with that scheme's symbol; once changed
/// from the system's default, a Default button puts it back.
struct SchemeSettingsRow: View {
    let option: SettingsOption
    let config: any SettingsStore
    let editing: SchemeEditing

    private static let resetHelp = "Back to the system's default in this look"

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Space.xs) {
            if case .custom = option.control {
                // A control of its own (the palette) under its title, the button at its side.
                HStack(alignment: .top) {
                    control
                    Spacer()
                    reset
                }
            } else {
                LabeledContent {
                    HStack(spacing: Design.Space.s) {
                        reset
                        control.labelsHidden().fixedSize()
                    }
                } label: {
                    HStack(spacing: Design.Space.xs) {
                        Image(systemName: editing.symbol)
                            .font(Design.Text.detail)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(editing.isLight ? "In the light look" : "In the dark look")
                        SettingsLabel(option.title, help: HelpTopic.explaining(setting: option.id))
                    }
                }
            }
            if let note = option.note {
                Text(RichText.attributed(note)).font(Design.Text.detail).foregroundStyle(.secondary)
            }
        }
    }

    private var control: some View {
        SettingsRow(option: option.unnoted, config: Self.store(config, option.id, editing))
    }

    /// Puts the system's default back, once it was changed in the look edited.
    @ViewBuilder private var reset: some View {
        if config.configuration.changes(option.id, light: editing.isLight) {
            Button("Default") {
                let key = option.id
                let light = editing.isLight
                config.update { $0.resetToNative(key, light: light) }
            }
            .controlSize(.small)
            .help(Self.resetHelp)
        }
    }

    /// Where the control of `key` reads and writes: the light look's values, or the configuration's own (the dark look).
    static func store(_ config: any SettingsStore, _ key: String, _ editing: SchemeEditing) -> any SettingsStore {
        editing.isLight ? LightSettingsStore(base: config, key: key) : config
    }
}
