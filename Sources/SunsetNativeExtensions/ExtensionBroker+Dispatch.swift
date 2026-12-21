internal import AemiJSON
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
                ctx.delegate.updatePaneMetadata(
                    bundleID: ctx.bundleID,
                    sessionID: sessionID,
                    metadata: Self.clampedMetadata(metadata)
                )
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
                return await handleAlert(
                    title: title,
                    message: message,
                    buttons: buttons,
                    destructiveIndex: destructiveIndex,
                    ctx: ctx
                )
            case .openFilePanel(let title, let files, let dirs, let multiple):
                return await handleFilePanel(title: title, files: files, dirs: dirs, multiple: multiple, ctx: ctx)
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
                let allow =
                    ExtensionAuthorizationPolicy.admitsPrivateAccess(
                        allowPrivateScope: ctx.allowPrivate ? 1 : 0,
                        requestedPrivate: includePrivate ? 1 : 0
                    ) == 1
                let panes = ctx.delegate.listPanes(includePrivate: allow)
                return .panes(allow ? panes : panes.filter { !$0.isPrivate })
            case .openPane(let kind, let state, let split):
                return handleOpenPane(kind: kind, state: state, split: split, ctx: ctx)
            case .openFile(let path, let line, let split):
                guard let canonical = Self.canonicalAbsolutePath(path) else { return .error("Invalid file path") }
                return ctx.delegate.openFile(canonicalPath: canonical, line: line, split: split)
                    .map { .paneOpened(paneID: $0) } ?? .error("Could not open file")
            case .focusPane(let paneID):
                return ctx.delegate.focusPane(paneID: paneID, includePrivate: ctx.allowPrivate)
                    ? .ok : .error("Pane not found")
            case .closePane(let paneID):
                return ctx.delegate.closePane(paneID: paneID, includePrivate: ctx.allowPrivate)
                    ? .ok : .error("Pane not found")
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
                    symbol: symbol.map { String($0.prefix(64)) },
                    tooltip: tooltip.map { String($0.prefix(256)) }
                )
                return .ok
            default:
                return .error("Unhandled standard request")
        }
    }

    private func handleOpenPane(
        kind: String,
        state: [String: String],
        split: Bool,
        ctx: RequestContext
    ) -> SunsetBrokerResponse {
        let extKind = SunsetExtensionPointID.extensionPaneKind(from: kind)
        let validSlug = extKind.map(SunsetExtensionManifest.isValidSlug) ?? false
        let stateBytes =
            (try? AemiJSON.JSONEncoder().encode(state).count) ?? (SunsetExtensionLimits.maxPaneStateBytes + 1)
        let admitted = ExtensionAuthorizationPolicy.admitsOpenPaneKind(
            isExtensionKind: extKind != nil ? 1 : 0,
            isValidSlug: validSlug ? 1 : 0,
            stateKeys: state.count,
            maxKeys: SunsetExtensionLimits.maxPaneStateKeys,
            stateBytes: stateBytes,
            maxBytes: SunsetExtensionLimits.maxPaneStateBytes
        )
        guard admitted == 1 else {
            if extKind == nil || !validSlug {
                return .denied(
                    scope: .workspaceManage,
                    reason:
                        "openPane only opens extension panes ('ext.<kind>'); use dedicated broker APIs for terminals, web, or files"
                )
            }
            return .error("Pane state exceeds size or key-count limits")
        }
        return ctx.delegate.openPane(kind: kind, state: state, split: split).map { .paneOpened(paneID: $0) }
            ?? .error("Could not open pane '\(kind)'")
    }

    private func handleAlert(
        title: String,
        message: String,
        buttons: [String],
        destructiveIndex: Int?,
        ctx: RequestContext
    ) async -> SunsetBrokerResponse {
        guard activeDialogs.insert(ctx.bundleID).inserted else {
            return .error("A dialog from this extension is already open")
        }
        defer { activeDialogs.remove(ctx.bundleID) }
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
    }

    private func handleFilePanel(
        title: String,
        files: Bool,
        dirs: Bool,
        multiple: Bool,
        ctx: RequestContext
    ) async -> SunsetBrokerResponse {
        guard activeDialogs.insert(ctx.bundleID).inserted else {
            return .error("A dialog from this extension is already open")
        }
        defer { activeDialogs.remove(ctx.bundleID) }
        let picked = await ctx.delegate.openFilePanel(
            bundleID: ctx.bundleID,
            extensionName: ctx.manifest.displayName,
            title: String(title.prefix(SunsetExtensionManifest.maxTitleLength)),
            canChooseFiles: files,
            canChooseDirectories: dirs,
            allowsMultiple: multiple
        )
        return .paths(picked)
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

    private static func clampedMetadata(_ metadata: SunsetPaneMetadata) -> SunsetPaneMetadata {
        SunsetPaneMetadata(
            title: String(metadata.title.prefix(SunsetExtensionManifest.maxTitleLength)),
            detail: metadata.detail.map { String($0.prefix(200)) },
            symbol: String(metadata.symbol.prefix(64)),
            progress: metadata.progress.map { min(max($0, 0), 1) },
            isEdited: metadata.isEdited,
            closeWarning: metadata.closeWarning.map { String($0.prefix(300)) },
            searchTerms: Array(metadata.searchTerms.prefix(32).map { String($0.prefix(80)) }),
            activeDirectory: metadata.activeDirectory.flatMap(canonicalAbsolutePath)
        )
    }
}
