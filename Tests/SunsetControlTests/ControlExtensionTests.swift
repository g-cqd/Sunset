import Foundation
import Testing

@testable import SunsetControl

@Suite("Control · Native Extensions & MCP Tools")
struct ControlExtensionTests {
    private func object(_ data: Data?) throws -> [String: Any] {
        let line = try #require(data)
        let parsed = try JSONSerialization.jsonObject(with: line)
        return try #require(parsed as? [String: Any])
    }

    @Test("ControlRequest and ControlReply round-trip native extension verbs cleanly")
    func controlLineRoundTrip() throws {
        let req = ControlRequest(.openExtension, pane: "atelier.git-diff", text: "/Users/gc/Developer/family/Sunset")
        let encoded = try ControlLine.encode(req)
        let decoded = try ControlLine.decode(ControlRequest.self, from: encoded)
        #expect(decoded == req)

        let reply = ControlReply(
            extensions: [
                ControlReply.Extension(
                    id: "studio.aemi.atelier.git-diff-extension",
                    displayName: "Git Diff",
                    enabled: true,
                    paneKinds: ["atelier.git-diff"],
                    grantedScopes: ["terminal.cwd.read", "ui.pane"]
                )
            ]
        )
        let replyEncoded = try ControlLine.encode(reply)
        let replyDecoded = try ControlLine.decode(ControlReply.self, from: replyEncoded)
        #expect(replyDecoded == reply)
    }

    @Test("MCP bridge exposes list_extensions and open_extension and formats replies")
    func mcpExtensionTools() throws {
        var captured: [ControlRequest] = []
        let bridge = MCPBridge(version: "1") { req in
            captured.append(req)
            switch req.verb {
                case .extensions:
                    return ControlReply(
                        extensions: [
                            ControlReply.Extension(
                                id: "studio.aemi.atelier.git-diff-extension",
                                displayName: "Git Diff",
                                enabled: true,
                                paneKinds: ["atelier.git-diff"],
                                grantedScopes: ["ui.pane"]
                            )
                        ]
                    )
                case .openExtension:
                    return ControlReply(text: "ext.\(req.pane ?? "")")
                default:
                    return ControlReply()
            }
        }

        let toolsResp = try object(bridge.reply(to: Data(#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#.utf8)))
        let names = ((toolsResp["result"] as? [String: Any])?["tools"] as? [[String: Any]])?
            .compactMap { $0["name"] as? String }
        #expect(names?.contains("list_extensions") == true)
        #expect(names?.contains("open_extension") == true)

        let listResp = try object(
            bridge.reply(
                to: Data(
                    #"{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"list_extensions","arguments":{}}}"#
                        .utf8
                )
            )
        )
        let listText =
            (((listResp["result"] as? [String: Any])?["content"] as? [[String: Any]])?.first?["text"] as? String) ?? ""
        #expect(listText.contains("Git Diff"))
        #expect(listText.contains("atelier.git-diff"))

        let openResp = try object(
            bridge.reply(
                to: Data(
                    #"{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"open_extension","arguments":{"kind":"atelier.git-diff","directory":"/tmp/repo"}}}"#
                        .utf8
                )
            )
        )
        let openText =
            (((openResp["result"] as? [String: Any])?["content"] as? [[String: Any]])?.first?["text"] as? String) ?? ""
        #expect(openText == "ext.atelier.git-diff")
        #expect(captured.last == ControlRequest(.openExtension, pane: "atelier.git-diff", text: "/tmp/repo"))
    }
}
