import Foundation

/// What "always allow" stores for a Claude permission request, checked before it is shown
/// and applied (#78). Only plain allow rules for the requested tool get through; whatever
/// else Claude suggests (other tools, modes, directories, wildcards kept for good) is dropped,
/// and without a valid rule "always allow" is not offered.
public struct AlwaysAllowScope: Equatable, Sendable {
    public enum Destination: String, CaseIterable, Sendable {
        case session
        case localSettings
        case projectSettings
        case userSettings

        public var title: String {
            switch self {
            case .session: "nur diese Sitzung"
            case .localSettings: "dieses Projekt (lokal)"
            case .projectSettings: "dieses Projekt (für alle im Repo)"
            case .userSettings: "alle Projekte"
            }
        }
    }

    public struct Rule: Equatable, Sendable {
        public let toolName: String
        /// e.g. "npm test:*" for Bash; nil means the whole tool.
        public let ruleContent: String?

        public var title: String { ruleContent.map { "\(toolName)(\($0))" } ?? toolName }
    }

    public struct Update: Equatable, Sendable {
        public let rules: [Rule]
        public let destination: Destination
    }

    public let updates: [Update]

    /// Shown in the island before anything is stored, e.g. "Bash(npm test:*) · dieses Projekt (lokal)".
    public var title: String {
        updates.map { update in
            update.rules.map(\.title).joined(separator: ", ") + " · " + update.destination.title
        }
        .joined(separator: "; ")
    }

    /// The `updatedPermissions` value for Claude's hook output, rebuilt from the checked
    /// fields only.
    public var permissionUpdates: [[String: Any]] {
        updates.map { update in
            [
                "type": "addRules",
                "behavior": "allow",
                "destination": update.destination.rawValue,
                "rules": update.rules.map { rule -> [String: Any] in
                    var value: [String: Any] = ["toolName": rule.toolName]
                    if let content = rule.ruleContent { value["ruleContent"] = content }
                    return value
                },
            ]
        }
    }

    /// Tools that only read; for them a whole-tool rule for the session is a safe fallback
    /// when Claude suggests nothing.
    static let readOnlyTools: Set<String> = ["Read", "Glob", "Grep", "LS", "NotebookRead", "WebSearch", "WebFetch"]

    /// Checks Claude's `permission_suggestions` for a request of `toolName`; nil if nothing
    /// may be offered.
    public static func from(suggestions: Any?, toolName: String) -> AlwaysAllowScope? {
        let updates = (suggestions as? [Any] ?? []).compactMap { update(from: $0, toolName: toolName) }
        if !updates.isEmpty { return AlwaysAllowScope(updates: updates) }
        guard readOnlyTools.contains(toolName) else { return nil }
        return AlwaysAllowScope(updates: [Update(rules: [Rule(toolName: toolName, ruleContent: nil)], destination: .session)])
    }

    private static func update(from suggestion: Any, toolName: String) -> Update? {
        guard let suggestion = suggestion as? [String: Any],
              suggestion["type"] as? String == "addRules",
              suggestion["behavior"] as? String == "allow",
              let destination = (suggestion["destination"] as? String).flatMap(Destination.init(rawValue:)),
              let rawRules = suggestion["rules"] as? [Any], !rawRules.isEmpty
        else { return nil }
        var rules: [Rule] = []
        for rawRule in rawRules {
            guard let rule = rawRule as? [String: Any], rule["toolName"] as? String == toolName else { return nil }
            let content = (rule["ruleContent"] as? String)?.trimmingCharacters(in: .whitespaces)
            let hasSubstance = content.map { !$0.trimmingCharacters(in: CharacterSet(charactersIn: "*: ")).isEmpty } ?? false
            // Stored rules must name something concrete; a bare tool or wildcard only for the session.
            if destination != .session, !hasSubstance { return nil }
            if content != nil, !hasSubstance { return nil }
            rules.append(Rule(toolName: toolName, ruleContent: hasSubstance ? content : nil))
        }
        return Update(rules: rules, destination: destination)
    }
}
