import Foundation
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetPane
import SunsetShell

/// Builds Command Bar and New Tab picker rows for enabled native ExtensionKit extensions.
@MainActor
enum NativeExtensionCommandRows {
    static func matchingRows(_ bar: CommandBar, typed: String?, tabs: TabsModel) -> [ChoiceRow] {
        guard let typed, !typed.isEmpty else { return [] }
        return paneRows(query: typed, bar: bar, tabs: tabs) + commandRows(query: typed, tabs: tabs)
    }

    static func paneRows(query: String, bar: CommandBar, tabs: TabsModel) -> [ChoiceRow] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        return AppNativeExtensions.shared.registry.enabledPaneKinds.compactMap { entry in
            let hay = "\(entry.pane.newTabTitle) \(entry.pane.displayName) \(entry.extension.displayName)".lowercased()
            guard needle.isEmpty || hay.contains(needle) else { return nil }
            let action = ChoiceAction("Open", symbol: "plus.square") {
                let blank =
                    bar.forNewPage && tabs.selectedContent?.isBlankPage == true ? tabs.workspace.selectedItem : nil
                tabs.bar = nil
                if let blank { tabs.close(item: blank.id) }
                AppNativeExtensions.shared.openNewPane(
                    extensionEntry: entry.extension,
                    paneKind: entry.pane,
                    in: tabs
                )
            }
            return makeRow(
                id: "ext-pane-\(entry.extension.id)-\(entry.pane.kind)",
                symbol: entry.pane.symbol,
                title: entry.pane.newTabTitle,
                subtitle: entry.extension.displayName,
                action: action
            )
        }
    }

    private static func commandRows(query: String, tabs: TabsModel) -> [ChoiceRow] {
        let needle = query.lowercased()
        return AppNativeExtensions.shared.registry.enabledCommands.compactMap { entry in
            let hay = "\(entry.command.title) \(entry.extension.displayName) \(entry.command.subtitle ?? "")"
                .lowercased()
            guard hay.contains(needle) else { return nil }
            let action = ChoiceAction("Run", symbol: "play") {
                tabs.bar = nil
                AppNativeExtensions.shared.invokeCommand(
                    extensionEntry: entry.extension,
                    command: entry.command,
                    in: tabs
                )
            }
            return makeRow(
                id: "ext-cmd-\(entry.extension.id)-\(entry.command.id)",
                symbol: entry.command.symbol,
                title: entry.command.title,
                subtitle: entry.command.subtitle ?? entry.extension.displayName,
                action: action
            )
        }
    }

    private static func makeRow(
        id: String,
        symbol: String,
        title: String,
        subtitle: String,
        action: ChoiceAction
    ) -> ChoiceRow {
        ChoiceRow(
            id: id,
            glyph: .symbol(symbol),
            title: title,
            subtitle: subtitle,
            accessory: "Extension",
            actions: [action]
        )
    }
}
