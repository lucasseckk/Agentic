import Foundation
import Synchronization
import Testing
@testable import AgenticCore

/// Runs the hook adapter against a real bridge server that answers with a fixed decision.
@Suite(.serialized)
struct AgentHookTests {
    let path = "/tmp/agentic-hook-\(UUID().uuidString.prefix(8)).sock"

    /// Starts a server that answers every request with `decision` (nil: never answers)
    /// and records what it received.
    func withServer(
        answering decision: @escaping @Sendable (PermissionRequest) -> PermissionDecision?,
        _ body: (BridgeClient, borrowing Mutex<[BridgeMessage]>) throws -> Void
    ) throws {
        let received = Mutex<[BridgeMessage]>([])
        let serverBox = Mutex<BridgeServer?>(nil)
        let server = try BridgeServer(socketPath: path, handlers: .init(
            onEvent: { event in received.withLock { $0.append(.event(event)) } },
            onRequest: { request in
                received.withLock { $0.append(.request(request)) }
                if let answer = decision(request) {
                    serverBox.withLock { $0?.respond(to: request.id, with: answer) }
                }
            },
            onWithdraw: { _ in }
        ))
        serverBox.withLock { $0 = server }
        defer { server.stop() }
        try body(BridgeClient(socketPath: path), received)
    }

    func hookInput(_ event: String, tool: String? = nil, input: [String: Any]? = nil, extra: [String: Any] = [:]) throws -> Data {
        var object: [String: Any] = ["hook_event_name": event, "session_id": "abc", "cwd": "/Users/me/Developer/Agentic"]
        object["tool_name"] = tool
        object["tool_input"] = input
        object.merge(extra) { $1 }
        return try JSONSerialization.data(withJSONObject: object)
    }

    func hookOutput(_ output: Data?) throws -> [String: Any] {
        let data = try #require(output)
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return try #require(object?["hookSpecificOutput"] as? [String: Any])
    }

    func decision(in output: Data?) throws -> [String: Any] {
        try #require(hookOutput(output)["decision"] as? [String: Any])
    }

    @Test func allowsPermission() throws {
        try withServer(answering: { _ in .allow }) { client, received in
            let output = AgentHook.handle(try hookInput("PermissionRequest", tool: "Bash", input: ["command": "git push"]), dialect: .claude, client: client, timeout: 5)
            let behavior = try decision(in: output)["behavior"] as? String
            #expect(behavior == "allow")
            guard case .request(let request) = received.withLock({ $0.last }) else {
                Issue.record("expected a request")
                return
            }
            #expect(request.title == "Bash")
            #expect(request.detail == "git push")
            #expect(request.session == SessionInfo(agent: "claude", sessionID: "abc", cwd: "/Users/me/Developer/Agentic"))
        }
    }

    @Test func deniesWithReason() throws {
        try withServer(answering: { _ in .denyWithReason("Erst Tests laufen lassen") }) { client, _ in
            let output = AgentHook.handle(try hookInput("PermissionRequest", tool: "Bash", input: ["command": "git push"]), dialect: .claude, client: client, timeout: 5)
            let decision = try decision(in: output)
            #expect(decision["behavior"] as? String == "deny")
            #expect(decision["message"] as? String == "Erst Tests laufen lassen")
            #expect(decision["interrupt"] == nil)
        }
    }

    @Test func allowAlwaysUsesClaudeSuggestions() throws {
        let suggestion: [String: Any] = [
            "type": "addRules", "rules": [["toolName": "Bash", "ruleContent": "npm test"]], "behavior": "allow", "destination": "localSettings",
        ]
        try withServer(answering: { _ in .allowAlways }) { client, _ in
            let input = try hookInput("PermissionRequest", tool: "Bash", input: ["command": "npm test"], extra: ["permission_suggestions": [suggestion]])
            let updates = try #require(decision(in: AgentHook.handle(input, dialect: .claude, client: client, timeout: 5))["updatedPermissions"] as? [[String: Any]])
            #expect(updates.first?["destination"] as? String == "localSettings")
        }
    }

    @Test func allowAlwaysFallsBackToSessionOnlyForReadOnlyTools() throws {
        try withServer(answering: { _ in .allowAlways }) { client, _ in
            let output = AgentHook.handle(try hookInput("PermissionRequest", tool: "WebFetch", input: ["url": "https://example.com"]), dialect: .claude, client: client, timeout: 5)
            let updates = try #require(decision(in: output)["updatedPermissions"] as? [[String: Any]])
            #expect(updates.first?["destination"] as? String == "session")
        }
    }

    @Test func allowAlwaysWithoutValidRuleAllowsOnlyOnce() throws {
        let tooBroad: [String: Any] = [
            "type": "addRules", "rules": [["toolName": "Bash", "ruleContent": "*"]], "behavior": "allow", "destination": "userSettings",
        ]
        let modeChange: [String: Any] = ["type": "setMode", "mode": "bypassPermissions", "destination": "session"]
        try withServer(answering: { _ in .allowAlways }) { client, received in
            let input = try hookInput("PermissionRequest", tool: "Bash", input: ["command": "rm -rf build"], extra: ["permission_suggestions": [tooBroad, modeChange]])
            let decision = try decision(in: AgentHook.handle(input, dialect: .claude, client: client, timeout: 5))
            #expect(decision["behavior"] as? String == "allow")
            #expect(decision["updatedPermissions"] == nil)
            guard case .request(let request) = received.withLock({ $0.last }) else {
                Issue.record("expected a request")
                return
            }
            #expect(request.alwaysAllowScope == nil)
        }
    }

    @Test func requestShowsTheRuleThatIsApplied() throws {
        let suggestion: [String: Any] = [
            "type": "addRules", "rules": [["toolName": "Bash", "ruleContent": "npm test:*"]], "behavior": "allow",
            "destination": "localSettings", "extra": "ignored",
        ]
        try withServer(answering: { _ in .allowAlways }) { client, received in
            let input = try hookInput("PermissionRequest", tool: "Bash", input: ["command": "npm test"], extra: ["permission_suggestions": [suggestion]])
            let updates = try #require(decision(in: AgentHook.handle(input, dialect: .claude, client: client, timeout: 5))["updatedPermissions"] as? [[String: Any]])
            #expect(updates.count == 1)
            #expect(updates[0]["extra"] == nil)
            #expect((updates[0]["rules"] as? [[String: Any]])?.first?["ruleContent"] as? String == "npm test:*")
            guard case .request(let request) = received.withLock({ $0.last }) else {
                Issue.record("expected a request")
                return
            }
            #expect(request.alwaysAllowScope == "Bash(npm test:*) · dieses Projekt (lokal)")
        }
    }

    @Test func timeoutInterruptsClaude() throws {
        try withServer(answering: { _ in nil }) { client, _ in
            let output = AgentHook.handle(try hookInput("PermissionRequest", tool: "Bash", input: ["command": "ls"]), dialect: .claude, client: client, timeout: 0.2)
            let decision = try decision(in: output)
            #expect(decision["behavior"] as? String == "deny")
            #expect(decision["interrupt"] as? Bool == true)
        }
    }

    @Test func withoutAppClaudeShowsItsOwnPrompt() throws {
        let client = BridgeClient(socketPath: path)
        #expect(AgentHook.handle(try hookInput("PermissionRequest", tool: "Bash", input: ["command": "ls"]), dialect: .claude, client: client, timeout: 5) == nil)
        #expect(AgentHook.handle(try hookInput("SessionStart"), dialect: .claude, client: client, timeout: 5) == nil)
    }

    @Test func reportsSessionEvents() throws {
        try withServer(answering: { _ in nil }) { client, received in
            for event in ["SessionStart", "UserPromptSubmit", "Stop", "SessionEnd", "Notification"] {
                let input = try hookInput(event)
                #expect(AgentHook.handle(input, dialect: .claude, client: client, timeout: 5) == nil)
            }
            let toolInput = try hookInput("PreToolUse", tool: "Read", input: ["file_path": "/a"])
            #expect(AgentHook.handle(toolInput, dialect: .claude, client: client, timeout: 5) == nil)
            // Events arrive asynchronously on the server's connection threads.
            let deadline = Date.now.addingTimeInterval(2)
            while received.withLock({ $0.count }) < 5, Date.now < deadline { usleep(10_000) }
            let kinds = received.withLock { messages in
                messages.compactMap { message -> SessionEvent.Kind? in
                    if case .event(let event) = message { event.kind } else { nil }
                }
            }
            #expect(Set(kinds) == [.started, .promptSubmitted, .stopped, .ended, .toolStarted])
        }
    }

    @Test func answersQuestionsWithChosenOption() throws {
        let question: [String: Any] = [
            "question": "Welches Framework?", "header": "Framework", "multiSelect": false,
            "options": [["label": "SwiftUI", "description": ""], ["label": "AppKit", "description": ""]],
        ]
        try withServer(answering: { $0.options.isEmpty ? nil : .choose(1) }) { client, received in
            let output = AgentHook.handle(try hookInput("PreToolUse", tool: "AskUserQuestion", input: ["questions": [question]]), dialect: .claude, client: client, timeout: 5)
            let specific = try hookOutput(output)
            #expect(specific["permissionDecision"] as? String == "allow")
            let updatedInput = try #require(specific["updatedInput"] as? [String: Any])
            #expect(updatedInput["answers"] as? [String: String] == ["Welches Framework?": "AppKit"])
            #expect((updatedInput["questions"] as? [Any])?.count == 1)

            let request = received.withLock { messages in
                messages.compactMap { message -> PermissionRequest? in
                    if case .request(let request) = message { request } else { nil }
                }.first
            }
            #expect(request?.options == ["SwiftUI", "AppKit"])
        }
    }

    @Test func leavesMultiSelectQuestionsToTerminal() throws {
        let question: [String: Any] = [
            "question": "Welche?", "header": "Auswahl", "multiSelect": true, "options": [["label": "A"], ["label": "B"]],
        ]
        try withServer(answering: { _ in .choose(0) }) { client, _ in
            let input = try hookInput("PreToolUse", tool: "AskUserQuestion", input: ["questions": [question]])
            #expect(AgentHook.handle(input, dialect: .claude, client: client, timeout: 5) == nil)
        }
    }

    @Test func codexTimeoutDeniesWithoutInterrupt() throws {
        try withServer(answering: { _ in nil }) { client, received in
            let input = try hookInput("PermissionRequest", tool: "shell", input: ["command": "rm -rf build"])
            let decision = try decision(in: AgentHook.handle(input, dialect: .codex, client: client, timeout: 0.2))
            #expect(decision["behavior"] as? String == "deny")
            #expect(decision["interrupt"] == nil, "Codex reserves interrupt and would fail closed")
            #expect((decision["message"] as? String)?.contains("halte an") == true)
            guard case .request(let request) = received.withLock({ $0.last }) else {
                Issue.record("expected a request")
                return
            }
            #expect(request.session.agent == "codex")
        }
    }

    func temporaryRules() -> CodexAllowRuleStore {
        CodexAllowRuleStore(url: URL(filePath: "/tmp/agentic-rules-\(UUID().uuidString.prefix(8)).json"))
    }

    @Test func codexAllowAlwaysStoresRuleAndSkipsTheNextRequest() throws {
        let rules = temporaryRules()
        defer { try? FileManager.default.removeItem(at: rules.url) }
        try withServer(answering: { _ in .allowAlways }) { client, received in
            let input = try hookInput("PermissionRequest", tool: "Bash", input: ["command": "swift build"])
            let first = try decision(in: AgentHook.handle(input, dialect: .codex, client: client, timeout: 5, codexRules: rules))
            #expect(first["behavior"] as? String == "allow")
            #expect(first["updatedPermissions"] == nil, "Codex fails closed on updatedPermissions")
            guard case .request(let request) = received.withLock({ $0.last }) else {
                Issue.record("expected a request")
                return
            }
            #expect(request.alwaysAllowScope == "swift build … in Agentic")
            #expect(rules.load() == [CodexAllowRule(kind: .command, prefix: ["swift", "build"], directory: "/Users/me/Developer/Agentic")])

            let count = received.withLock { $0.count }
            let again = try hookInput("PermissionRequest", tool: "Bash", input: ["command": "swift build -c release"])
            let second = try decision(in: AgentHook.handle(again, dialect: .codex, client: client, timeout: 5, codexRules: rules))
            #expect(second["behavior"] as? String == "allow")
            #expect(received.withLock { $0.count } == count, "answered from the stored rule without asking")
        }
    }

    @Test func codexAllowAlwaysWithoutSafeRuleAllowsOnce() throws {
        let rules = temporaryRules()
        defer { try? FileManager.default.removeItem(at: rules.url) }
        try withServer(answering: { _ in .allowAlways }) { client, received in
            let input = try hookInput("PermissionRequest", tool: "Bash", input: ["command": "swift build && rm -rf ~"])
            let decision = try decision(in: AgentHook.handle(input, dialect: .codex, client: client, timeout: 5, codexRules: rules))
            #expect(decision["behavior"] as? String == "allow")
            guard case .request(let request) = received.withLock({ $0.last }) else {
                Issue.record("expected a request")
                return
            }
            #expect(request.alwaysAllowScope == nil, "no Immer button without a safe rule")
            #expect(rules.load().isEmpty)
        }
    }

    @Test func codexLeavesQuestionToolAlone() throws {
        let question: [String: Any] = ["question": "Welche?", "options": [["label": "A"]], "multiSelect": false]
        try withServer(answering: { _ in .choose(0) }) { client, _ in
            let input = try hookInput("PreToolUse", tool: "AskUserQuestion", input: ["questions": [question]])
            #expect(AgentHook.handle(input, dialect: .codex, client: client, timeout: 5) == nil)
        }
    }

    @Test func summaryPrefersCommandOverOtherFields() {
        #expect(AgentHook.summary(of: ["command": "ls", "description": "List"]) == "ls")
        #expect(AgentHook.summary(of: ["file_path": "/a.swift", "content": "x"]) == "/a.swift")
        #expect(AgentHook.summary(of: [:]) == nil)
    }
}

struct HookInstallerTests {
    let bridge = "/Applications/Agentic.app/Contents/MacOS/agentic-bridge"

    func hooks(in data: Data) throws -> [String: [[String: Any]]] {
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return try #require(object?["hooks"] as? [String: [[String: Any]]])
    }

    @Test func installsIntoEmptySettings() throws {
        let data = try HookInstaller.install(into: nil, bridgePath: bridge, dialect: .claude)
        #expect(HookInstaller.isInstalled(in: data, dialect: .claude))
        let permission = try #require(hooks(in: data)["PermissionRequest"]?.first)
        let handler = try #require((permission["hooks"] as? [[String: Any]])?.first)
        #expect(handler["command"] as? String == "'\(bridge)' claude-hook")
        #expect(handler["timeout"] as? Int == 620)
    }

    @Test func keepsOtherSettingsAndHooks() throws {
        let existing = """
            {"theme":"dark","hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"my-guard.sh"}]}]}}
            """
        let data = try HookInstaller.install(into: Data(existing.utf8), bridgePath: bridge, dialect: .claude)
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        #expect(object?["theme"] as? String == "dark")
        let preToolUse = try #require(hooks(in: data)["PreToolUse"])
        #expect(preToolUse.count == 2)
        #expect(preToolUse.first?["matcher"] as? String == "Bash")
    }

    @Test func reinstallReplacesInsteadOfDuplicating() throws {
        let first = try HookInstaller.install(into: nil, bridgePath: "/old/agentic-bridge", dialect: .claude)
        let second = try HookInstaller.install(into: first, bridgePath: bridge, dialect: .claude)
        let groups = try #require(hooks(in: second)["PermissionRequest"])
        #expect(groups.count == 1)
        let handler = try #require((groups.first?["hooks"] as? [[String: Any]])?.first)
        #expect(handler["command"] as? String == "'\(bridge)' claude-hook")
    }

    @Test func uninstallRemovesOnlyAgenticHooks() throws {
        let existing = """
            {"theme":"dark","hooks":{"Stop":[{"hooks":[{"type":"command","command":"say fertig"}]}]}}
            """
        let installed = try HookInstaller.install(into: Data(existing.utf8), bridgePath: bridge, dialect: .claude)
        let removed = try HookInstaller.uninstall(from: installed, dialect: .claude)
        #expect(!HookInstaller.isInstalled(in: removed, dialect: .claude))
        let remaining = try hooks(in: removed)
        #expect(Array(remaining.keys) == ["Stop"])
        #expect(remaining["Stop"]?.count == 1)
    }

    @Test func uninstallDropsEmptyHooksKey() throws {
        let installed = try HookInstaller.install(into: Data("{\"theme\":\"dark\"}".utf8), bridgePath: bridge, dialect: .claude)
        let removed = try HookInstaller.uninstall(from: installed, dialect: .claude)
        let object = try JSONSerialization.jsonObject(with: removed) as? [String: Any]
        #expect(object?["hooks"] == nil)
        #expect(object?["theme"] as? String == "dark")
    }

    @Test func codexStatusHooksBlockOnlyBriefly() throws {
        let data = try HookInstaller.install(into: nil, bridgePath: bridge, dialect: .codex)
        #expect(HookInstaller.isInstalled(in: data, dialect: .codex))
        #expect(!HookInstaller.isInstalled(in: data, dialect: .claude))
        let start = try #require(hooks(in: data)["SessionStart"]?.first)
        let handler = try #require((start["hooks"] as? [[String: Any]])?.first)
        #expect(handler["command"] as? String == "'\(bridge)' codex-hook")
        #expect(handler["async"] == nil)
        #expect(handler["timeout"] as? Int == 5)
    }

    @Test func quotesPathsWithSpaces() {
        #expect(HookInstaller.command(bridgePath: "/My Apps/agentic-bridge", dialect: .claude) == "'/My Apps/agentic-bridge' claude-hook")
    }
}
