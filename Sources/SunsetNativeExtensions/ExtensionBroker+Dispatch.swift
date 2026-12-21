internal import Foundation
internal import SunsetExtensionKit

extension ExtensionBroker {
    func dispatch(_ request: SunsetBrokerRequest, context: RequestContext) async -> SunsetBrokerResponse {
        switch request.requiredScope.tier {
            case .baseline: return await dispatchBaseline(request, ctx: context)
            case .standard: return dispatchStandard(request, ctx: context)
            case .elevated: return await dispatchElevated(request, ctx: context)
        }
    }

    private func dispatchBaseline(_ request: SunsetBrokerRequest, ctx: RequestContext) async -> SunsetBrokerResponse {
        switch request {
            case .updateMetadata(let sessionID, let metadata):
                ctx.delegate.updatePaneMetadata(bundleID: ctx.bundleID, sessionID: sessionID, metadata: metadata)
                return .ok
            case .persistState(let sessionID, let state):
                guard SunsetExtensionCodec.validatePaneState(state) else {
                    return .error("Pane state exceeds size or key-count limits")
                }
                ctx.delegate.persistPaneState(bundleID: ctx.bundleID, sessionID: sessionID, state: state)
                return .ok
            case .requestFocus(let sessionID):
                ctx.delegate.requestPaneFocus(bundleID: ctx.bundleID, sessionID: sessionID)
                return .ok
            case .requestClose(let sessionID):
                ctx.delegate.requestPaneClose(bundleID: ctx.bundleID, sessionID: sessionID)
                return .ok
            case .bubbleKeyEvent(let sessionID, let chord):
                ctx.delegate.handleBubbledKeyEvent(bundleID: ctx.bundleID, sessionID: sessionID, chord: chord)
                return .ok
            case .presentAlert(let title, let message, let buttons, let destructiveIndex):
                let bounded = Array(buttons.prefix(4))
                let clamped = destructiveIndex.flatMap { ($0 >= 0 && $0 < bounded.count) ? $0 : nil }
                let idx = await ctx.delegate.presentAttributedAlert(
                    extensionName: ctx.manifest.displayName,
                    title: String(title.prefix(SunsetExtensionManifest.maxTitleLength)),
                    message: String(message.prefix(1024)),
                    buttons: bounded.isEmpty ? ["OK"] : bounded,
                    destructiveIndex: clamped
                )
                return .alertResult(buttonIndex: idx)
            case .openFilePanel(let title, let files, let dirs, let multiple):
                let picked = await ctx.delegate.openFilePanel(
                    extensionName: ctx.manifest.displayName,
                    title: String(title.prefix(SunsetExtensionManifest.maxTitleLength)),
                    canChooseFiles: files,
                    canChooseDirectories: dirs,
                    allowsMultiple: multiple
                )
                return .paths(picked)
            case .storageDirectory:
                let dir = Self.isolatedStorageURL(root: ctx.delegate.extensionDataRoot, bundleID: ctx.bundleID)
                try? FileManager.default.createDirectory(
                    at: dir,
                    withIntermediateDirectories: true,
                    attributes: [.posixPermissions: 0o700]
                )
                return .storagePath(dir.path)
            default:
                return .error("Unhandled baseline request")
        }
    }

    private func dispatchStandard(_ request: SunsetBrokerRequest, ctx: RequestContext) -> SunsetBrokerResponse {
        switch request {
            case .listPanes(let includePrivate):
                let panes = ctx.delegate.listPanes(includePrivate: includePrivate && ctx.allowPrivate)
                return .panes(ctx.allowPrivate ? panes : panes.filter { !$0.isPrivate })
            case .openPane(let kind, let state, let split):
                guard SunsetExtensionCodec.validatePaneState(state) else {
                    return .error("Pane state exceeds size or key-count limits")
                }
                return ctx.delegate.openPane(kind: kind, state: state, split: split).map { .paneOpened(paneID: $0) }
                    ?? .error("Could not open pane '\(kind)'")
            case .openFile(let path, let line, let split):
                guard let canonical = Self.canonicalAbsolutePath(path) else { return .error("Invalid file path") }
                return ctx.delegate.openFile(canonicalPath: canonical, line: line, split: split)
                    .map {
                        .paneOpened(paneID: $0)
                    } ?? .error("Could not open file")
            case .focusPane(let paneID):
                return ctx.delegate.focusPane(paneID: paneID) ? .ok : .error("Pane not found")
            case .closePane(let paneID):
                return ctx.delegate.closePane(paneID: paneID) ? .ok : .error("Pane not found")
            case .activeTerminalDirectory:
                return .directory(ctx.delegate.activeTerminalDirectory(includePrivate: ctx.allowPrivate))
            case .listDocuments:
                let docs = ctx.delegate.listDocuments(includePrivate: ctx.allowPrivate)
                return .panes(ctx.allowPrivate ? docs : docs.filter { !$0.isPrivate })
            case .readDocument(let paneID):
                return .text(ctx.delegate.readDocument(paneID: paneID, includePrivate: ctx.allowPrivate))
            case .createDocument(let title, let content):
                return ctx.delegate.createDocument(title: title, content: content).map { .paneOpened(paneID: $0) }
                    ?? .error("Could not create document")
            case .listWebTabs:
                let tabs = ctx.delegate.listWebTabs(includePrivate: ctx.allowPrivate)
                return .panes(ctx.allowPrivate ? tabs : tabs.filter { !$0.isPrivate })
            case .postNotification(let title, let body):
                return postNotification(title: title, body: body, ctx: ctx)
            case .writeClipboard(let text):
                ctx.delegate.writeClipboard(text: text)
                return .ok
            case .updateStatusItem(let text, let symbol, let tooltip):
                ctx.delegate.updateStatusItem(
                    bundleID: ctx.bundleID,
                    text: text.map { String($0.prefix(64)) },
                    symbol: symbol,
                    tooltip: tooltip.map { String($0.prefix(256)) }
                )
                return .ok
            default:
                return .error("Unhandled standard request")
        }
    }

    private func dispatchElevated(_ request: SunsetBrokerRequest, ctx: RequestContext) async -> SunsetBrokerResponse {
        switch request {
            case .readTerminal(let paneID, let maxLines):
                return .text(
                    ctx.delegate.readTerminal(
                        paneID: paneID,
                        maxLines: min(max(maxLines, 1), 20_000),
                        includePrivate: ctx.allowPrivate,
                        redactNoEcho: true
                    )
                )
            case .writeTerminal(let paneID, let text):
                return await handleTerminalWrite(paneID: paneID, text: text, ctx: ctx)
            case .spawnTerminal(let directory, let command):
                let canonicalDir = directory.flatMap(Self.canonicalAbsolutePath)
                if directory != nil, canonicalDir == nil { return .error("Invalid directory path") }
                return ctx.delegate.spawnTerminal(directory: canonicalDir, command: command)
                    .map {
                        .paneOpened(paneID: $0)
                    } ?? .error("Could not spawn terminal")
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
                return ctx.delegate.createWorkspaceBookmark(canonicalPath: canonical, readWrite: readWrite)
                    .map {
                        .bookmark($0)
                    } ?? .error("Could not create security-scoped bookmark")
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

    private func postNotification(title: String, body: String, ctx: RequestContext) -> SunsetBrokerResponse {
        if let last = lastNotificationTime[ctx.bundleID], ctx.now.timeIntervalSince(last) < 1.0 {
            return .error("Notification rate limit exceeded (1/s)")
        }
        lastNotificationTime[ctx.bundleID] = ctx.now
        ctx.delegate.postNotification(
            extensionName: ctx.manifest.displayName,
            title: String(title.prefix(SunsetExtensionManifest.maxTitleLength)),
            body: String(body.prefix(512))
        )
        return .ok
    }

    private func handleTerminalWrite(paneID: String?, text: String, ctx: RequestContext) async -> SunsetBrokerResponse {
        let needsPrompt: Bool =
            switch ctx.grant.terminalWritePolicy {
                case .allow: false
                case .oncePerSession: !sessionApprovedTerminalWrite.contains(ctx.bundleID)
                case .alwaysAsk: true
            }
        if needsPrompt {
            let preview = String(text.prefix(120)).replacingOccurrences(of: "\n", with: "↵")
            let answer = await ctx.delegate.presentAttributedAlert(
                extensionName: ctx.manifest.displayName,
                title: "Allow typing into terminal?",
                message: "“\(ctx.manifest.displayName)” wants to send text to your terminal:\n\(preview)",
                buttons: ["Cancel", "Allow"],
                destructiveIndex: nil
            )
            guard answer == 1 else {
                return .denied(scope: .terminalWrite, reason: "User declined terminal write")
            }
            if ctx.grant.terminalWritePolicy == .oncePerSession {
                sessionApprovedTerminalWrite.insert(ctx.bundleID)
            }
        }
        return ctx.delegate.writeTerminal(paneID: paneID, text: text, includePrivate: ctx.allowPrivate)
            ? .ok : .error("Target terminal unavailable")
    }
}
