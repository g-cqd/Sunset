internal import Foundation
internal import SunsetExtensionKit

extension ExtensionBroker {
    func dispatchElevated(_ request: SunsetBrokerRequest, ctx: RequestContext) async -> SunsetBrokerResponse {
        switch request {
            case .readTerminal(let paneID, let maxLines):
                let bounded = ExtensionAuthorizationPolicy.clampedTerminalReadLines(
                    requested: min(max(maxLines, -1_000_000), 1_000_000),
                    maxCap: 20_000
                )
                return .text(
                    ctx.delegate.readTerminal(
                        paneID: paneID,
                        maxLines: bounded,
                        includePrivate: ctx.allowPrivate,
                        redactNoEcho: true
                    )
                )
            case .writeTerminal(let paneID, let text):
                return await handleTerminalWrite(paneID: paneID, text: text, ctx: ctx)
            case .spawnTerminal(let directory, let command):
                return await handleSpawnTerminal(directory: directory, command: command, ctx: ctx)
            case .navigateWeb(let paneID, let rawURL, let newTab):
                guard let url = Self.validatedWebURL(rawURL) else {
                    return .denied(scope: .webNavigate, reason: "Only http:// and https:// URLs are allowed")
                }
                return ctx.delegate.navigateWeb(
                    paneID: paneID,
                    url: url,
                    newTab: newTab,
                    includePrivate: ctx.allowPrivate
                ) ? .ok : .error("Could not navigate web tab")
            case .requestWorkspaceBookmark(let path, let readWrite):
                guard let canonical = Self.canonicalAbsolutePath(path) else { return .error("Invalid workspace path") }
                return ctx.delegate
                    .createWorkspaceBookmark(
                        bundleID: ctx.bundleID,
                        canonicalPath: canonical,
                        readWrite: readWrite
                    )
                    .map { .bookmark($0) }
                    ?? .denied(
                        scope: .filesWorkspace,
                        reason: "Path is not inside an open Sunset workspace or user-picked folder"
                    )
            case .readClipboard:
                return .text(ctx.delegate.readClipboard())
            case .sendToAsk(let prompt, let contextTitle, let workingDirectory):
                let canonicalDir = workingDirectory.flatMap(Self.canonicalAbsolutePath)
                return ctx.delegate.sendToAsk(
                    prompt: prompt,
                    contextTitle: contextTitle,
                    workingDirectory: canonicalDir
                ) ? .ok : .error("Ask bridge unavailable")
            default:
                return .error("Unhandled elevated request")
        }
    }

    private func handleTerminalWrite(paneID: String?, text: String, ctx: RequestContext) async -> SunsetBrokerResponse {
        guard await confirmTerminalAction(title: "Allow typing into terminal?", preview: text, ctx: ctx) else {
            return .denied(scope: .terminalWrite, reason: "User declined terminal write")
        }
        return ctx.delegate.writeTerminal(paneID: paneID, text: text, includePrivate: ctx.allowPrivate)
            ? .ok : .error("Target terminal unavailable")
    }

    private func handleSpawnTerminal(
        directory: String?,
        command: String?,
        ctx: RequestContext
    ) async -> SunsetBrokerResponse {
        let canonicalDir = directory.flatMap(Self.canonicalAbsolutePath)
        if directory != nil, canonicalDir == nil { return .error("Invalid directory path") }
        if let command, !command.isEmpty {
            guard await confirmTerminalAction(title: "Allow running terminal command?", preview: command, ctx: ctx)
            else {
                return .denied(scope: .terminalSpawn, reason: "User declined terminal command")
            }
        }
        return ctx.delegate.spawnTerminal(directory: canonicalDir, command: command)
            .map { .paneOpened(paneID: $0) } ?? .error("Could not spawn terminal")
    }

    private func confirmTerminalAction(title: String, preview: String, ctx: RequestContext) async -> Bool {
        let needsPrompt: Bool =
            switch ctx.grant.terminalWritePolicy {
                case .allow: false
                case .oncePerSession: !sessionApprovedTerminalWrite.contains(ctx.bundleID)
                case .alwaysAsk: true
            }
        guard needsPrompt else { return true }
        guard activeDialogs.insert(ctx.bundleID).inserted else { return false }
        defer { activeDialogs.remove(ctx.bundleID) }
        let safePreview = String(preview.prefix(120)).replacingOccurrences(of: "\n", with: "↵")
        let answer = await ctx.delegate.presentAttributedAlert(
            extensionName: ctx.manifest.displayName,
            title: title,
            message: "“\(ctx.manifest.displayName)” wants to run in your terminal:\n\(safePreview)",
            buttons: ["Cancel", "Allow"],
            destructiveIndex: nil
        )
        guard answer == 1 else { return false }
        if ctx.grant.terminalWritePolicy == .oncePerSession {
            sessionApprovedTerminalWrite.insert(ctx.bundleID)
        }
        return true
    }
}
