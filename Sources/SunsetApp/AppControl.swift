import Foundation
import SunsetConfig
import SunsetControl
import SunsetCore
import SunsetExtensionKit
import SunsetNativeExtensions
import SunsetPane
import SunsetRuntime
import SunsetShellModel
import SunsetTerminalModel
import SunsetWeb

/// The app asked from outside (`sunset`, ADR-0129): the control socket listens while `control.enabled` is on, and each
/// request is answered on the main actor from the windows' panes.
@MainActor enum AppControl {
    private static var server: ControlServer?
    private static var control = Configuration.Control()

    /// Listens or stops as `control` says.
    static func apply(_ new: Configuration.Control) {
        control = new
        guard new.enabled != (server != nil) else { return }
        if new.enabled {
            let started = ControlServer()
            do {
                try started.start { request, peer in await answer(request, from: peer) }
                server = started
            } catch {
                FileHandle.standardError.write(Data("sunset: the control socket did not open: \(error)\n".utf8))
            }
        } else {
            server?.stop()
            server = nil
            ControlApprovals.forget()
        }
    }

    static func answer(_ request: ControlRequest, from peer: ControlPeer) async -> ControlReply {
        guard control.enabled else { return .failure("control from outside is off") }
        guard await ControlApprovals.allows(peer, typing: control.typing) else {
            return .failure("not allowed: the person refused this session")
        }
        switch request.verb {
            case .list: return ControlReply(panes: panes())
            case .commands:
                var rows = AppCommand.table.filter(\.inBar)
                    .map { command in
                        let key = CommandKeys.shared.sequence(for: command.id)?.symbols ?? ""
                        return "\(command.id.rawValue)\t\(command.title)\t\(key)"
                    }
                if !ManagedPolicy.current.forbidsExtensions {
                    rows += AppNativeExtensions.shared.registry.enabledCommands.map { entry in
                        let key = entry.command.defaultShortcut ?? ""
                        return "ext:\(entry.extension.id):\(entry.command.id)\t\(entry.command.title)\t\(key)"
                    }
                }
                return ControlReply(commands: rows)
            case .run: return run(request.text ?? "")
            case .read: return read(request)
            case .type: return type(request)
            case .wait: return await wait(request)
            case .extensions: return listExtensions()
            case .openExtension: return openExtension(kind: request.pane ?? "", directory: request.text)
        }
    }

    private static func listExtensions() -> ControlReply {
        guard !ManagedPolicy.current.forbidsExtensions else {
            return .failure("extensions are disabled by device policy")
        }
        let registry = AppNativeExtensions.shared.registry
        let items = registry.extensions.map { ext in
            let grant = registry.grantStore.grant(for: ext.id)
            return ControlReply.Extension(
                id: ext.id,
                displayName: ext.displayName,
                enabled: grant?.enabled ?? false,
                paneKinds: ext.manifest?.paneKinds.map(\.kind) ?? [],
                grantedScopes: Array(grant?.effectiveScopes ?? []).map(\.rawValue).sorted()
            )
        }
        return ControlReply(extensions: items)
    }

    private static func openExtension(kind: String, directory: String?) -> ControlReply {
        guard !ManagedPolicy.current.forbidsExtensions else {
            return .failure("extensions are disabled by device policy")
        }
        guard !kind.isEmpty else { return .failure("open-extension requires a pane kind (sunset extensions)") }
        let descriptorKind = SunsetExtensionPointID.descriptorKind(for: kind)
        guard let match = AppNativeExtensions.shared.registry.extensionEntry(forDescriptorKind: descriptorKind),
            AppNativeExtensions.shared.registry.isEnabled(match.extension.id),
            let paneSpec = match.extension.manifest?.paneKinds.first(where: { $0.kind == match.paneKind })
        else {
            return .failure("no enabled native extension for kind '\(kind)'")
        }
        var extra: [String: String] = [:]
        if let directory, !directory.isEmpty {
            guard let canonical = ExtensionBroker.canonicalAbsolutePath(directory) else {
                return .failure("invalid directory path '\(directory)'")
            }
            extra["directory"] = canonical
            extra["repo"] = canonical
        }
        AppNativeExtensions.shared.openNewPane(extensionEntry: match.extension, paneKind: paneSpec, extraState: extra)
        return ControlReply(text: descriptorKind)
    }

    /// Every pane of every window's tabs, the window in front first.
    private static func panes() -> [ControlReply.Pane] {
        TabRegistry.shared.allWindows().enumerated()
            .flatMap { index, entry in
                entry.tabs.workspace.items.flatMap(\.panes)
                    .compactMap { pane in
                        guard let content = entry.tabs.content(pane) else { return nil }
                        return ControlReply.Pane(
                            id: pane.uuidString,
                            kind: content.descriptor.kind,
                            title: content.title,
                            detail: content.detail,
                            window: index,
                            shown: entry.tabs.shownPane == pane
                        )
                    }
            }
    }

    /// The pane `name` names, marked as driven (`DrivenPanes`); nil when there is none or the person stopped it.
    private static func content(_ name: String?) -> (any PaneContent)? {
        guard let content = found(name), DrivenPanes.shared.drive(content) else { return nil }
        return content
    }

    /// The pane `name` names: "shown" (the window in front's), else an id from `list`.
    private static func found(_ name: String?) -> (any PaneContent)? {
        let windows = TabRegistry.shared.allWindows()
        if name == nil || name == "shown" {
            guard let tabs = windows.first?.tabs, let pane = tabs.shownPane else { return nil }
            return tabs.content(pane)
        }
        guard let name, let id = PaneID(uuidString: name) else { return nil }
        return windows.lazy.compactMap { $0.tabs.content(id) }.first
    }

    private static func run(_ name: String) -> ControlReply {
        if name.hasPrefix("ext:") {
            guard !ManagedPolicy.current.forbidsExtensions else {
                return .failure("extensions are disabled by device policy")
            }
            let parts = name.dropFirst(4).split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2,
                let match = AppNativeExtensions.shared.registry.enabledCommands.first(where: {
                    $0.extension.id == parts[0] && $0.command.id == parts[1]
                })
            else { return .failure("no enabled extension command \(name)") }
            AppNativeExtensions.shared.invokeCommand(extensionEntry: match.extension, command: match.command, in: nil)
            return ControlReply()
        }
        guard let id = AppCommand.ID(rawValue: name) else { return .failure("no command \(name) (sunset commands)") }
        guard AppCommandRunner.isEnabled(id) else { return .failure("\(name) would do nothing now") }
        AppCommandRunner.run(id)
        return ControlReply()
    }

    private static func read(_ request: ControlRequest) -> ControlReply {
        switch content(request.pane) {
            case let terminal as TerminalModel:
                guard let screen = terminal.lastScreen else { return ControlReply(text: "") }
                if let since = request.since { return following(screen, since: since) }
                var reply = ControlReply(text: text(of: screen, scrollback: min(max(request.lines ?? 0, 0), 100_000)))
                reply.next = screen.scrollbackCount + shownRows(of: screen)
                return reply
            case let page as WebContent:
                return ControlReply(text: [page.url?.absoluteString ?? "", page.title].joined(separator: "\n"))
            case let other?: return ControlReply(text: [other.title, other.detail ?? ""].joined(separator: "\n"))
            case nil: return .failure("no pane \(request.pane ?? "shown") (sunset list), or it was stopped")
        }
    }

    private static func type(_ request: ControlRequest) -> ControlReply {
        guard control.typing else { return .failure("typing into terminals is off (Settings › General › Control)") }
        guard let terminal = content(request.pane) as? TerminalModel else { return .failure("not a terminal") }
        terminal.send(.text(request.text ?? ""))
        return ControlReply()
    }

    /// Until the terminal's screen shows the text; at most ten minutes.
    private static func wait(_ request: ControlRequest) async -> ControlReply {
        guard let wanted = request.text, !wanted.isEmpty else { return .failure("wait for what?") }
        let seconds = min(max(request.timeout ?? 30, 0), 600)
        let runtime = Runtime.live
        let end = runtime.uptime() + .seconds(seconds)
        var turn = 0
        while runtime.uptime() < end {
            // Marked (and the person's stop heard) every five seconds, not every look.
            let pane = turn % 50 == 0 ? content(request.pane) : found(request.pane)
            turn += 1
            guard let terminal = pane as? TerminalModel else { return .failure("not a terminal, or it was stopped") }
            if let screen = terminal.lastScreen, text(of: screen, scrollback: 0).contains(wanted) {
                return ControlReply(text: wanted)
            }
            await runtime.sleep(for: .milliseconds(100))
        }
        return .failure("not shown after \(Int(seconds)) s")
    }

    /// The lines from `since` on, counted from the first of the history, to the screen's last written row; the next to
    /// read from. A line still on the screen can be read again, changed, as the program rewrites it.
    private static func following(_ screen: Screen, since: Int) -> ControlReply {
        let history = screen.scrollbackCount
        let end = history + shownRows(of: screen)
        let start = min(max(since, 0), end)
        let lines = (start ..< end)
            .map { line in
                line < history ? screen.scrollbackText(line: line) : screen.text(row: line - history)
            }
        var reply = ControlReply(text: lines.joined(separator: "\n"))
        // The screen's lines are given again next time: a prompt or a progress line changes in place.
        reply.next = max(start, history)
        return reply
    }

    /// How many of the screen's rows are written: up to the last that is not empty.
    private static func shownRows(of screen: Screen) -> Int {
        var rows = screen.rows
        while rows > 0, screen.text(row: rows - 1).isEmpty { rows -= 1 }
        return rows
    }

    /// The screen's rows as text, `scrollback` lines of history before them; trailing empty rows left out.
    private static func text(of screen: Screen, scrollback: Int) -> String {
        let history = max(screen.scrollbackCount - scrollback, 0) ..< screen.scrollbackCount
        var lines = history.map { screen.scrollbackText(line: $0) } + (0 ..< screen.rows).map { screen.text(row: $0) }
        while lines.last?.isEmpty == true { lines.removeLast() }
        return lines.joined(separator: "\n")
    }
}
