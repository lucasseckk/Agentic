import Foundation

/// The hook flavour of an agent. Claude Code and Codex share the hook format but
/// differ in what a hook may answer.
public enum HookDialect: String, CaseIterable, Sendable {
    case claude
    case codex

    /// Agent name in bridge messages.
    public var agent: String { rawValue }

    /// The `agentic-bridge` subcommand the hooks call.
    public var subcommand: String { "\(rawValue)-hook" }

    /// Claude can stop the agent like ESC; Codex reserves `interrupt` and fails closed.
    var supportsInterrupt: Bool { self == .claude }

    /// Claude accepts `updatedPermissions` for "always allow"; Codex has no equivalent.
    var supportsPermissionUpdates: Bool { self == .claude }

    /// Claude's AskUserQuestion tool can be answered from a PreToolUse hook.
    var answersQuestions: Bool { self == .claude }

    /// Claude runs `async` hooks in the background; Codex hooks always block briefly.
    var supportsAsyncHooks: Bool { self == .claude }
}

/// Translates agent hook calls (JSON on stdin) into bridge messages and the app's
/// answers back into hook output. Never fails the hook: without the app, the agent
/// simply shows its normal terminal prompt.
public enum AgentHook {
    /// Returns the JSON to print on stdout, or nil to let the agent continue normally.
    public static func handle(
        _ input: Data, dialect: HookDialect, client: BridgeClient, timeout: TimeInterval,
        codexRules: CodexAllowRuleStore = CodexAllowRuleStore()
    ) -> Data? {
        guard let hook = try? JSONSerialization.jsonObject(with: input) as? [String: Any],
              let eventName = hook["hook_event_name"] as? String,
              let sessionID = hook["session_id"] as? String
        else { return nil }
        let cwd = hook["cwd"] as? String ?? ""
        let toolName = hook["tool_name"] as? String ?? ""
        let toolInput = hook["tool_input"] as? [String: Any] ?? [:]
        // Sessions started outside a repository are named after the repository they work in.
        let label = GitRepository.label(forDirectory: cwd)
            ?? workingDirectory(of: toolInput, cwd: cwd).flatMap(GitRepository.label(forDirectory:))
        let session = SessionInfo(agent: dialect.agent, sessionID: sessionID, cwd: cwd, tty: ControllingTerminal.path, label: label)

        switch eventName {
        case "SessionStart":
            report(.started, session: session, client: client)
        case "UserPromptSubmit":
            report(.promptSubmitted, session: session, client: client)
        case "Stop":
            report(.stopped, session: session, client: client)
        case "SessionEnd":
            report(.ended, session: session, client: client)
        case "PreToolUse":
            report(.toolStarted, detail: toolName, session: session, client: client)
            if dialect.answersQuestions, toolName == "AskUserQuestion" {
                return askQuestions(toolInput, session: session, client: client, timeout: timeout)
            }
        case "PermissionRequest":
            return askPermission(
                hook, dialect: dialect, toolName: toolName, toolInput: toolInput, session: session,
                client: client, timeout: timeout, codexRules: codexRules
            )
        default:
            break
        }
        return nil
    }

    /// The directory a tool works in: the folder of a file it touches, or the target of a
    /// leading `cd` in a shell command.
    static func workingDirectory(of toolInput: [String: Any], cwd: String) -> String? {
        for key in ["file_path", "notebook_path", "path"] {
            if let path = toolInput[key] as? String, !path.isEmpty {
                return URL(filePath: expand(path, cwd: cwd)).deletingLastPathComponent().path
            }
        }
        guard let command = toolInput["command"] as? String,
              let match = command.firstMatch(of: /(?:^|&&|;|\|\|)\s*cd\s+["']?([^\s"';&|]+)/)
        else { return nil }
        return expand(String(match.1), cwd: cwd)
    }

    private static func expand(_ path: String, cwd: String) -> String {
        let expanded = (path as NSString).expandingTildeInPath
        return expanded.hasPrefix("/") ? expanded : URL(filePath: cwd).appending(path: expanded).path
    }

    private static func report(_ kind: SessionEvent.Kind, detail: String? = nil, session: SessionInfo, client: BridgeClient) {
        try? client.send(SessionEvent(session: session, kind: kind, detail: detail))
    }

    // MARK: Permission requests

    private static func askPermission(
        _ hook: [String: Any], dialect: HookDialect, toolName: String, toolInput: [String: Any],
        session: SessionInfo, client: BridgeClient, timeout: TimeInterval, codexRules: CodexAllowRuleStore
    ) -> Data? {
        // Checked once here, so the island shows exactly what is applied below.
        let alwaysAllow = dialect.supportsPermissionUpdates
            ? AlwaysAllowScope.from(suggestions: hook["permission_suggestions"], toolName: toolName) : nil
        // Codex cannot store permissions, so Agentic keeps the rules itself (#91).
        var codexRule: CodexAllowRule?
        if !dialect.supportsPermissionUpdates {
            if codexRules.allows(toolName: toolName, toolInput: toolInput, cwd: session.cwd) {
                return permissionDecision(["behavior": "allow"])
            }
            codexRule = CodexAllowRule.candidate(toolName: toolName, toolInput: toolInput, cwd: session.cwd)
        }
        let request = PermissionRequest(
            session: session, title: toolName, detail: summary(of: toolInput),
            alwaysAllowScope: alwaysAllow?.title ?? codexRule?.title
        )
        let decision: [String: Any]
        do {
            switch try client.ask(request, timeout: timeout) {
            case .allow:
                decision = ["behavior": "allow"]
            case .allowAlways:
                // Without a checked rule only this once.
                if let alwaysAllow {
                    decision = ["behavior": "allow", "updatedPermissions": alwaysAllow.permissionUpdates]
                } else if let codexRule {
                    try? codexRules.add(codexRule)
                    decision = ["behavior": "allow"]
                } else {
                    decision = ["behavior": "allow"]
                }
            case .denyWithReason(let reason):
                decision = ["behavior": "deny", "message": reason]
            case .deny, .choose:
                decision = ["behavior": "deny", "message": "Vom Nutzer in Agentic abgelehnt."]
            }
        } catch BridgeError.timedOut where dialect.supportsInterrupt {
            // Like pressing ESC: the tool does not run and Claude stops.
            decision = ["behavior": "deny", "message": "Keine Antwort in Agentic, Anfrage abgebrochen.", "interrupt": true]
        } catch BridgeError.timedOut {
            // Without interrupt the closest to ESC is a denial that tells the agent to stop.
            decision = [
                "behavior": "deny",
                "message": "Keine Antwort in Agentic, Anfrage abgebrochen. Führe den Befehl nicht aus, halte an und warte auf den Nutzer.",
            ]
        } catch {
            return nil
        }
        return permissionDecision(decision)
    }

    private static func permissionDecision(_ decision: [String: Any]) -> Data? {
        json(["hookSpecificOutput": ["hookEventName": "PermissionRequest", "decision": decision]])
    }

    /// The part of the tool input the user needs to decide, e.g. the shell command.
    static func summary(of toolInput: [String: Any]) -> String? {
        for key in ["command", "file_path", "url", "pattern", "description", "prompt"] {
            if let value = toolInput[key] as? String, !value.isEmpty {
                return value
            }
        }
        guard !toolInput.isEmpty, let data = json(toolInput) else { return nil }
        return String(decoding: data.prefix(300), as: UTF8.self)
    }

    // MARK: Questions (AskUserQuestion)

    /// Asks each question in the island and answers the tool directly. Multi-select
    /// questions stay in the terminal.
    private static func askQuestions(
        _ toolInput: [String: Any], session: SessionInfo, client: BridgeClient, timeout: TimeInterval
    ) -> Data? {
        guard let questions = toolInput["questions"] as? [[String: Any]], !questions.isEmpty,
              !questions.contains(where: { $0["multiSelect"] as? Bool == true })
        else { return nil }

        var answers: [String: String] = [:]
        for question in questions {
            guard let text = question["question"] as? String,
                  let labels = (question["options"] as? [[String: Any]])?.compactMap({ $0["label"] as? String }),
                  !labels.isEmpty
            else { return nil }
            let request = PermissionRequest(
                session: session, title: question["header"] as? String ?? "Frage", detail: text, options: labels
            )
            do {
                switch try client.ask(request, timeout: timeout) {
                case .choose(let index) where labels.indices.contains(index):
                    answers[text] = labels[index]
                case .denyWithReason(let reason):
                    return preToolUseDenial(reason)
                case .deny:
                    return preToolUseDenial("Der Nutzer hat die Frage in Agentic abgelehnt.")
                default:
                    return nil
                }
            } catch BridgeError.timedOut {
                return json(["continue": false, "stopReason": "Keine Antwort in Agentic, Frage abgebrochen."])
            } catch {
                return nil
            }
        }

        var updatedInput = toolInput
        updatedInput["answers"] = answers
        return json(["hookSpecificOutput": [
            "hookEventName": "PreToolUse", "permissionDecision": "allow", "updatedInput": updatedInput,
        ]])
    }

    private static func preToolUseDenial(_ reason: String) -> Data? {
        json(["hookSpecificOutput": [
            "hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": reason,
        ]])
    }

    private static func json(_ object: Any) -> Data? {
        try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    }
}
