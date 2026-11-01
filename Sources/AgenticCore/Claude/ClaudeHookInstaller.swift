import Foundation

/// Adds and removes Agentic's hooks in Claude Code's `settings.json` without touching
/// other settings or hooks. Agentic's entries are recognized by their command.
public enum ClaudeHookInstaller {
    /// Longer than the island's timeout, so the bridge decides, not Claude Code.
    static var requestTimeout: Int { Int(AgenticDefaults.requestTimeout) + 20 }
    /// Events that only report status and must not slow Claude Code down.
    static let statusEvents = ["SessionStart", "UserPromptSubmit", "Stop", "SessionEnd"]
    /// Events that may wait for an answer from the island.
    static let blockingEvents = ["PreToolUse", "PermissionRequest"]

    public static func command(bridgePath: String) -> String {
        "'\(bridgePath.replacingOccurrences(of: "'", with: "'\\''"))' claude-hook"
    }

    public static func isInstalled(in settings: Data?) -> Bool {
        guard let hooks = (try? object(from: settings))?["hooks"] as? [String: Any] else { return false }
        return (statusEvents + blockingEvents).allSatisfy { event in
            (hooks[event] as? [[String: Any]] ?? []).contains { group in
                (group["hooks"] as? [[String: Any]] ?? []).contains(where: isAgenticHook)
            }
        }
    }

    /// Returns the settings with Agentic's hooks for `bridgePath`, replacing older ones.
    public static func install(into settings: Data?, bridgePath: String) throws -> Data {
        var root = try object(from: settings)
        var hooks = removingAgenticHooks(from: root["hooks"] as? [String: Any] ?? [:])
        let command = command(bridgePath: bridgePath)

        for event in statusEvents {
            hooks[event] = (hooks[event] as? [Any] ?? []) + [
                ["hooks": [["type": "command", "command": command, "async": true]]],
            ]
        }
        for event in blockingEvents {
            hooks[event] = (hooks[event] as? [Any] ?? []) + [
                ["matcher": "*", "hooks": [["type": "command", "command": command, "timeout": requestTimeout]]],
            ]
        }
        root["hooks"] = hooks
        return try data(from: root)
    }

    /// Returns the settings without Agentic's hooks; everything else stays.
    public static func uninstall(from settings: Data?) throws -> Data {
        var root = try object(from: settings)
        let hooks = removingAgenticHooks(from: root["hooks"] as? [String: Any] ?? [:])
        root["hooks"] = hooks.isEmpty ? nil : hooks
        return try data(from: root)
    }

    private static func isAgenticHook(_ hook: [String: Any]) -> Bool {
        (hook["command"] as? String)?.hasSuffix("agentic-bridge' claude-hook") == true
    }

    private static func removingAgenticHooks(from hooks: [String: Any]) -> [String: Any] {
        var result: [String: Any] = [:]
        for (event, value) in hooks {
            guard let groups = value as? [[String: Any]] else {
                result[event] = value
                continue
            }
            let cleaned = groups.compactMap { group -> [String: Any]? in
                guard let handlers = group["hooks"] as? [[String: Any]] else { return group }
                let remaining = handlers.filter { !isAgenticHook($0) }
                if remaining.isEmpty { return nil }
                var group = group
                group["hooks"] = remaining
                return group
            }
            if !cleaned.isEmpty { result[event] = cleaned }
        }
        return result
    }

    private static func object(from settings: Data?) throws -> [String: Any] {
        guard let settings, !settings.isEmpty else { return [:] }
        guard let object = try JSONSerialization.jsonObject(with: settings) as? [String: Any] else {
            throw CocoaError(.propertyListReadCorrupt)
        }
        return object
    }

    private static func data(from object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }
}
