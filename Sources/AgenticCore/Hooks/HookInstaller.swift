import Foundation

/// Adds and removes Agentic's hooks in an agent's hook file (Claude Code's
/// `settings.json`, Codex's `hooks.json`) without touching other settings or hooks.
/// Agentic's entries are recognized by their command.
public enum HookInstaller {
    /// Longer than the longest settable island timeout, so the bridge decides, not the
    /// agent, and changing the timeout needs no reinstall.
    static let requestTimeout = Int(AgenticDefaults.requestTimeoutRange.upperBound) + 20
    /// Events that only report status and must not slow Claude Code down.
    static let statusEvents = ["SessionStart", "UserPromptSubmit", "Stop", "SessionEnd"]
    /// Events that may wait for an answer from the island.
    static let blockingEvents = ["PreToolUse", "PermissionRequest"]

    /// Hook timeout for status events, which must never hold up the agent.
    static let statusTimeout = 5

    public static func command(bridgePath: String, dialect: HookDialect) -> String {
        "'\(bridgePath.replacingOccurrences(of: "'", with: "'\\''"))' \(dialect.subcommand)"
    }

    public static func isInstalled(in settings: Data?, dialect: HookDialect) -> Bool {
        guard let hooks = (try? object(from: settings))?["hooks"] as? [String: Any] else { return false }
        return (statusEvents + blockingEvents).allSatisfy { event in
            (hooks[event] as? [[String: Any]] ?? []).contains { group in
                (group["hooks"] as? [[String: Any]] ?? []).contains { isAgenticHook($0, dialect: dialect) }
            }
        }
    }

    /// Installed, but written by an older Agentic (e.g. with a shorter hook timeout).
    public static func needsUpdate(in settings: Data?, bridgePath: String, dialect: HookDialect) -> Bool {
        guard isInstalled(in: settings, dialect: dialect),
              let current = try? object(from: settings),
              let updated = try? object(from: install(into: settings, bridgePath: bridgePath, dialect: dialect))
        else { return false }
        return !NSDictionary(dictionary: current).isEqual(to: updated)
    }

    /// The bridge the installed hooks call, nil without Agentic hooks.
    public static func installedBridgePath(in settings: Data?, dialect: HookDialect) -> String? {
        guard let hooks = (try? object(from: settings))?["hooks"] as? [String: Any] else { return nil }
        let suffix = "' \(dialect.subcommand)"
        for case let groups as [[String: Any]] in hooks.values {
            for handler in groups.flatMap({ $0["hooks"] as? [[String: Any]] ?? [] }) where isAgenticHook(handler, dialect: dialect) {
                guard let command = handler["command"] as? String, command.hasPrefix("'") else { continue }
                return String(command.dropFirst().dropLast(suffix.count)).replacingOccurrences(of: "'\\''", with: "'")
            }
        }
        return nil
    }

    /// Whether automatic maintenance may rewrite the hooks for `bridgePath`: they are
    /// outdated for this bridge, or they point to a bridge that no longer exists (the app
    /// moved). Hooks of another existing Agentic build are left alone, so test builds
    /// never take them over.
    public static func needsAutomaticUpdate(
        in settings: Data?, bridgePath: String, dialect: HookDialect, fileExists: (String) -> Bool
    ) -> Bool {
        guard let installed = installedBridgePath(in: settings, dialect: dialect),
              needsUpdate(in: settings, bridgePath: bridgePath, dialect: dialect)
        else { return false }
        return installed == bridgePath || !fileExists(installed)
    }

    /// Returns the settings with Agentic's hooks for `bridgePath`, replacing older ones.
    public static func install(into settings: Data?, bridgePath: String, dialect: HookDialect) throws -> Data {
        var root = try object(from: settings)
        var hooks = removingAgenticHooks(from: root["hooks"] as? [String: Any] ?? [:], dialect: dialect)
        let command = command(bridgePath: bridgePath, dialect: dialect)
        let statusHandler: [String: Any] = dialect.supportsAsyncHooks
            ? ["type": "command", "command": command, "async": true]
            : ["type": "command", "command": command, "timeout": statusTimeout]

        for event in statusEvents {
            hooks[event] = (hooks[event] as? [Any] ?? []) + [["hooks": [statusHandler]]]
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
    public static func uninstall(from settings: Data?, dialect: HookDialect) throws -> Data {
        var root = try object(from: settings)
        let hooks = removingAgenticHooks(from: root["hooks"] as? [String: Any] ?? [:], dialect: dialect)
        root["hooks"] = hooks.isEmpty ? nil : hooks
        return try data(from: root)
    }

    private static func isAgenticHook(_ hook: [String: Any], dialect: HookDialect) -> Bool {
        (hook["command"] as? String)?.hasSuffix("agentic-bridge' \(dialect.subcommand)") == true
    }

    private static func removingAgenticHooks(from hooks: [String: Any], dialect: HookDialect) -> [String: Any] {
        var result: [String: Any] = [:]
        for (event, value) in hooks {
            guard let groups = value as? [[String: Any]] else {
                result[event] = value
                continue
            }
            let cleaned = groups.compactMap { group -> [String: Any]? in
                guard let handlers = group["hooks"] as? [[String: Any]] else { return group }
                let remaining = handlers.filter { !isAgenticHook($0, dialect: dialect) }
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
