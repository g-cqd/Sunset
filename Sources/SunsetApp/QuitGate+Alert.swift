import SunsetShell
import SunsetShellModel

extension QuitGate {
    /// The question in an alert, not on a window: when no window is left to hold the sheet (the last one closed, which
    /// quits the app: only edits are asked about, anything else lost with no window to show it goes), or when the window
    /// did not show it (`decide`). Edits offer Save All; Cancel opens what has edits.
    func askInAlert(_ found: [QuitLoss], windowless: Bool) {
        let documents = found.filter { $0.kind == .document }
        let asked = windowless ? documents : found
        guard !asked.isEmpty else { return answer(quit: true) }
        let message = asked.map(\.text).joined(separator: "\n")
        guard !documents.isEmpty else {
            let alert = SunsetAlert(
                title: "Quit Sunset?",
                message: "Quitting now would lose:\n" + message,
                buttons: [.plain("Quit"), .cancel("Cancel")],
                defaultButton: 0
            )
            return SunsetAlerts.show(alert) { [self] pressed in answer(quit: pressed == 0) }
        }
        let alert = SunsetAlert(
            title: "Do you want to save your changes before quitting?",
            message: message,
            buttons: [.plain("Save All and Quit"), .cancel("Cancel"), .destructive("Quit Without Saving")],
            defaultButton: 0
        )
        SunsetAlerts.show(alert) { [self] pressed in
            switch pressed {
                case 0: saveAllAndQuit()
                case 2: answer(quit: true)
                default:
                    answer(quit: false)
                    for file in documents.compactMap(\.file) { AppActions.shared.openDocument(at: file) }
            }
        }
    }
}
