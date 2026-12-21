internal import Foundation

extension SunsetExtensionBridge {
    /// Claims an isolated `SunsetPaneSession` for a mounted `"pane"` scene instance.
    /// Pairs with an already-delivered `openPane` frame if present, or registers a waiting slot for the next one.
    public func claimSession() -> SunsetPaneSession {
        if !unclaimedSessions.isEmpty {
            return unclaimedSessions.removeFirst()
        }
        let session = SunsetPaneSession(bridge: self, theme: theme)
        awaitingViewSessions.append(session)
        return session
    }

    /// Releases a claimed `SunsetPaneSession` when its scene view disappears.
    public func releaseSession(_ session: SunsetPaneSession) {
        sessionsByID[session.sessionID] = nil
        connectionBySession[session.sessionID] = nil
        unclaimedSessions.removeAll { $0 === session }
        awaitingViewSessions.removeAll { $0 === session }
    }

    @discardableResult
    public func handleHostMessage(
        _ message: SunsetHostToExtensionMessage,
        from connectionID: ObjectIdentifier? = nil
    ) -> SunsetExtensionReply {
        switch message {
            case .describeManifest:
                return .manifest(manifest)
            case .openPane(let id, let kind, let newState, let dir):
                if let connectionID { self.connectionBySession[id] = connectionID }
                self.sessionID = id
                self.paneKind = kind
                self.state = newState
                self.initialDirectory = dir
                bindSession(id: id, kind: kind, state: newState, dir: dir)
                onOpenPane?(kind, newState, dir)
                return .ok
            case .updateContext(let id, let context):
                if let connectionID { self.connectionBySession[id] = connectionID }
                self.theme = context
                sessionsByID[id]?.theme = context
                return .ok
            case .invokeCommand(let commandID, let targetSessionID, let args):
                if let targetSessionID, let session = sessionsByID[targetSessionID] {
                    session.onCommand?(commandID, args)
                } else {
                    onCommand?(commandID, args)
                }
                return .ok
            case .closePane(let id):
                self.connectionBySession[id] = nil
                self.sessionsByID[id] = nil
                self.unclaimedSessions.removeAll { $0.sessionID == id }
                return .ok
            case .updateGrantedScopes(let scopes):
                self.grantedScopes = Set(scopes).union(SunsetExtensionScope.baselineSet)
                return .ok
        }
    }

    private func bindSession(id: UUID, kind: String, state: [String: String], dir: String?) {
        let session: SunsetPaneSession
        if let existing = sessionsByID[id] {
            session = existing
        } else if !awaitingViewSessions.isEmpty {
            session = awaitingViewSessions.removeFirst()
            session.sessionID = id
            sessionsByID[id] = session
        } else {
            session = SunsetPaneSession(bridge: self, sessionID: id, theme: theme)
            sessionsByID[id] = session
            unclaimedSessions.append(session)
        }
        session.paneKind = kind
        session.state = state
        session.initialDirectory = dir
    }
}
