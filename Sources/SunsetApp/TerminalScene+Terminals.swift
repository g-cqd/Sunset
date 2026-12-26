import AppKit
import SunsetAppCore
import SunsetConfig
import SunsetHost
import SunsetMarkdown
import SunsetPane
import SunsetPrivate
import SunsetRender
import SunsetShell
import SunsetShellBridge
import SunsetTerminal
import SunsetWeb
import SwiftUI

/// The window's settings given to its terminals.
extension TerminalScene {
    var terminalSettings: TerminalSettings {
        TerminalSettings(
            colors: colors,
            padding: configuration.terminalPadding,
            backgroundAlpha: configuration.backgroundAlpha,
            scroll: configuration.scroll,
            renderer: configuration.renderer,
            blink: blinkSchedule
        )
    }

    /// Gives `model` the window's settings and ensures any stale cached surface is re-rendered with them.
    func configure(_ model: TerminalModel) {
        model.apply(terminalSettings)
    }

    func forEachModel(_ body: (TerminalModel) -> Void) {
        for model in tabs.allTerminals { body(model) }
    }
}
