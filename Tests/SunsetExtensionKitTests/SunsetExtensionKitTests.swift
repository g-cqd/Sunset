import AemiJSON
import Foundation
import SunsetExtensionKit
import Testing

@Suite("SunsetExtensionKit · Scopes, Manifest Validation & Wire Codec")
struct SunsetExtensionKitTests {
    @Test("All 27 scopes have non-empty labels, consent summaries, and valid risk tiers")
    func scopeCatalogCompleteness() {
        #expect(SunsetExtensionScope.allCases.count == 27)
        for scope in SunsetExtensionScope.allCases {
            #expect(!scope.displayName.isEmpty)
            #expect(!scope.consentSummary.isEmpty)
            #expect(scope.isImplicit == (scope.tier == .baseline))
        }
        #expect(SunsetExtensionScope.baselineSet == [.uiPane, .uiSettings, .uiTheme, .uiDialogs, .storageOwn])
        #expect(!SunsetExtensionScope.baselineSet.contains(.terminalWrite))
        #expect(!SunsetExtensionScope.baselineSet.contains(.privateWindows))
    }

    @Test(
        "Manifest validation accepts well-formed manifest and rejects unsafe identifiers, duplicates, and bounds violations"
    )
    func manifestValidation() throws {
        let valid = SunsetExtensionManifest(
            id: "atelier.git-diff",
            displayName: "Git Diff",
            summary: "High-performance Git diff and code review viewer.",
            version: "1.0.0",
            symbol: "arrow.left.arrow.right.square",
            paneKinds: [
                .init(
                    kind: "atelier.git-diff",
                    displayName: "Git Diff",
                    symbol: "arrow.left.arrow.right.square",
                    newTabTitle: "New Git Diff",
                    supportsDirectory: true
                )
            ],
            hasSettings: true,
            settingsKeywords: ["git", "diff", "intraline"],
            commands: [
                .init(id: "open-active-repo", title: "Open Git Diff for Current Folder")
            ],
            fileHandlers: [
                .init(paneKind: "atelier.git-diff", extensions: ["diff", "patch"], handlesDirectories: true)
            ],
            requestedScopes: [.uiPane, .uiSettings, .uiTheme, .terminalCwdRead, .workspaceManage, .filesHandlers]
        )
        #expect(try valid.validated() == valid)

        var badVersion = valid
        badVersion.protocolVersion = 99
        #expect(throws: SunsetExtensionManifest.ValidationError.unsupportedProtocolVersion(99)) {
            _ = try badVersion.validated()
        }

        var badSlug = valid
        badSlug.id = "../escape"
        #expect(throws: SunsetExtensionManifest.ValidationError.invalidIdentifier("../escape")) {
            _ = try badSlug.validated()
        }

        var unknownHandler = valid
        unknownHandler.fileHandlers = [.init(paneKind: "nonexistent")]
        #expect(throws: SunsetExtensionManifest.ValidationError.unknownFileHandlerPaneKind("nonexistent")) {
            _ = try unknownHandler.validated()
        }

        var dupCmd = valid
        dupCmd.commands = [.init(id: "dup", title: "A"), .init(id: "dup", title: "B")]
        #expect(throws: SunsetExtensionManifest.ValidationError.duplicateIdentifier(field: "commands", id: "dup")) {
            _ = try dupCmd.validated()
        }
    }

    @Test("Wire codec round-trips host & broker messages and enforces frame and pane-state bounds")
    func wireCodecAndBounds() throws {
        let session = UUID()
        let hostMsg = SunsetHostToExtensionMessage.openPane(
            sessionID: session,
            kind: "atelier.git-diff",
            state: ["repo": "/tmp/demo"],
            initialDirectory: "/tmp/demo"
        )
        let encoded = try SunsetExtensionCodec.encode(hostMsg)
        let decoded = try SunsetExtensionCodec.decode(SunsetHostToExtensionMessage.self, from: encoded)
        #expect(decoded == hostMsg)

        let req = SunsetBrokerRequest.writeTerminal(paneID: "p1", text: "ls\n")
        #expect(req.requiredScope == .terminalWrite)
        let reqData = try SunsetExtensionCodec.encode(req)
        let reqDecoded = try SunsetExtensionCodec.decode(SunsetBrokerRequest.self, from: reqData)
        #expect(reqDecoded == req)

        // Pane state key-count and byte-size limits
        #expect(SunsetExtensionCodec.validatePaneState(["repo": "/Users/gc/Developer"]))
        let tooManyKeys = Dictionary(uniqueKeysWithValues: (0 ..< 65).map { ("k\($0)", "v") })
        #expect(!SunsetExtensionCodec.validatePaneState(tooManyKeys))
        let tooLarge = ["blob": String(repeating: "x", count: 70_000)]
        #expect(!SunsetExtensionCodec.validatePaneState(tooLarge))
    }

    @Test("PaneDescriptor kind prefixing round-trips cleanly")
    func descriptorKindHelpers() {
        #expect(SunsetExtensionPointID.descriptorKind(for: "atelier.git-diff") == "ext.atelier.git-diff")
        #expect(SunsetExtensionPointID.descriptorKind(for: "ext.atelier.git-diff") == "ext.atelier.git-diff")
        #expect(SunsetExtensionPointID.extensionPaneKind(from: "ext.atelier.git-diff") == "atelier.git-diff")
        #expect(SunsetExtensionPointID.extensionPaneKind(from: "terminal") == nil)
        #expect(SunsetExtensionPointID.extensionPaneKind(from: "ext.") == nil)
    }

    @Test("Wire codec rejects duplicate JSON keys via AemiJSON")
    func wireCodecRejectsDuplicateKeys() {
        let smuggled = Data(#"{"id":"a","id":"b","displayName":"X","summary":"","version":"1"}"#.utf8) as NSData
        #expect(throws: JSONError.self) {
            _ = try SunsetExtensionCodec.decode(SunsetExtensionManifest.self, from: smuggled)
        }
    }

    @MainActor
    @Test("SunsetExtensionBridge isolates multiple simultaneous SunsetPaneSession instances")
    func multiPaneSessionIsolation() {
        let manifest = SunsetExtensionManifest(
            id: "atelier.git-diff",
            displayName: "Git Diff",
            summary: "Viewer",
            version: "1.0.0"
        )
        let bridge = SunsetExtensionBridge(manifest: manifest)
        let idA = UUID()
        let idB = UUID()

        // Pane A opens before view claims; Pane B claims before openPane arrives (tests both orderings!).
        bridge.handleHostMessage(
            .openPane(sessionID: idA, kind: "git-diff", state: ["repo": "/repoA"], initialDirectory: "/repoA")
        )
        let sessionA = bridge.claimSession()
        let sessionB = bridge.claimSession()
        bridge.handleHostMessage(
            .openPane(sessionID: idB, kind: "git-diff", state: ["repo": "/repoB"], initialDirectory: "/repoB")
        )

        #expect(sessionA.sessionID == idA)
        #expect(sessionA.state["repo"] == "/repoA")
        #expect(sessionB.sessionID == idB)
        #expect(sessionB.state["repo"] == "/repoB")

        // Theme & commands target only the matching session.
        var commandsA: [String] = []
        var commandsB: [String] = []
        sessionA.onCommand = { id, _ in commandsA.append(id) }
        sessionB.onCommand = { id, _ in commandsB.append(id) }

        bridge.handleHostMessage(.updateContext(sessionID: idB, context: SunsetThemeContext(isDark: false)))
        #expect(sessionA.theme.isDark == true)
        #expect(sessionB.theme.isDark == false)

        bridge.handleHostMessage(.invokeCommand(commandID: "refresh", sessionID: idA, arguments: [:]))
        #expect(commandsA == ["refresh"])
        #expect(commandsB.isEmpty)

        bridge.releaseSession(sessionA)
        bridge.releaseSession(sessionB)
    }
}
