import AppKit
import Foundation
import Testing
@testable import Vibex

@MainActor
@Suite struct BetaFeaturesTests {
    /// A private defaults domain per test, so nothing touches the real app's switches.
    private func features(qa: Bool? = nil) -> BetaFeatures {
        let store = UserDefaults(suiteName: "VibexTests.beta.\(UUID().uuidString)")!
        if let qa { store.set(qa, forKey: BetaFeatures.Key.qa) }
        return BetaFeatures(store: store)
    }

    @Test func `QA is off by default and the switch is remembered`() {
        let store = UserDefaults(suiteName: "VibexTests.beta.\(UUID().uuidString)")!
        let first = BetaFeatures(store: store)
        #expect(first.qa == false)
        first.qa = true
        #expect(BetaFeatures(store: store).qa == true)
    }

    @Test func `a saved QA tab comes back only while QA is on`() {
        #expect(features().restorableEditorTab("qa") == nil)
        #expect(features(qa: true).restorableEditorTab("qa") == "qa")
        #expect(features().restorableEditorTab("design") == "design")
        #expect(features().restorableEditorTab(nil) == nil)
    }

    @Test func `the reason QA is unavailable names the Settings path`() throws {
        #expect(features(qa: true).qaUnavailableReason == nil)
        let reason = try #require(features().qaUnavailableReason)
        #expect(reason.contains("beta feature"))
        #expect(reason.contains("Settings › General › Beta Features"))
    }

    @Test func `the QA menu item and ⌘5 come and go with the switch`() {
        let view = NSMenu(title: "View")
        let qa = view.addItem(withTitle: "QA", action: #selector(MainWindowController.showQA(_:)), keyEquivalent: "5")
        let main = NSMenu()
        main.addItem(withTitle: "View", action: nil, keyEquivalent: "").submenu = view

        MainMenu.applyBetaFeatures(features(), to: main)
        #expect(qa.isHidden)
        #expect(qa.keyEquivalent.isEmpty)

        MainMenu.applyBetaFeatures(features(qa: true), to: main)
        #expect(!qa.isHidden)
        #expect(qa.keyEquivalent == "5")
    }

    @Test func `gated tools leave tools-list and say why when called`() async throws {
        let gate = features()
        let registry = ToolRegistry()
        registry.register(Tool(name: "echo", description: "echoes", inputSchema: Schema.object()) { _ in .text("echo") })
        registry.register([Tool(name: "qa_run", description: "runs", inputSchema: Schema.object()) { _ in .text("ran") }]) { gate.qaUnavailableReason }
        let server = MCPServer(registry: registry)

        #expect(try await toolNames(server) == ["echo"])
        let call = await server.handle(body: Data(#"{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"qa_run","arguments":{}}}"#.utf8))
        let result = try #require((try JSONSerialization.jsonObject(with: call.body) as? [String: Any])?["result"] as? [String: Any])
        #expect(result["isError"] as? Bool == true)
        let text = try #require((result["content"] as? [[String: Any]])?.first?["text"] as? String)
        #expect(text.contains("Settings › General › Beta Features"))

        gate.qa = true
        #expect(try await toolNames(server) == ["echo", "qa_run"])
        let ran = await server.handle(body: Data(#"{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"qa_run","arguments":{}}}"#.utf8))
        let ranText = ((try JSONSerialization.jsonObject(with: ran.body) as? [String: Any])?["result"] as? [String: Any]).flatMap { ($0["content"] as? [[String: Any]])?.first?["text"] as? String }
        #expect(ranText == "ran")
    }

    private func toolNames(_ server: MCPServer) async throws -> [String] {
        let list = await server.handle(body: Data(#"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#.utf8))
        let tools = ((try JSONSerialization.jsonObject(with: list.body) as? [String: Any])?["result"] as? [String: Any])?["tools"] as? [[String: Any]]
        return tools?.compactMap { $0["name"] as? String } ?? []
    }
}
