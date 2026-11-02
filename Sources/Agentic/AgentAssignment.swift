import AgenticCore
import Foundation

/// Which agent each agent tab shows, chosen in the settings. By default Agent 1 is
/// Claude and Agent 2 is Codex; a custom agent is named by the `agent` field of its
/// bridge messages.
extension IslandTab {
    var agent: String? {
        guard let key = agentDefaultsKey, let standard = defaultAgent else { return nil }
        let value = UserDefaults.standard.string(forKey: key)?.trimmingCharacters(in: .whitespaces) ?? ""
        return value.isEmpty ? standard : value
    }

    /// Defaults key of the tab's agent, e.g. "tab.agent1".
    var agentDefaultsKey: String? {
        self == .home ? nil : "tab.\(rawValue)"
    }

    var defaultAgent: String? {
        switch self {
        case .agent1: "claude"
        case .agent2: "codex"
        case .home: nil
        }
    }

    /// The agent's name for the tab bar, e.g. "Claude".
    var displayTitle: String {
        agent.map(Self.displayName(ofAgent:)) ?? title
    }

    static func displayName(ofAgent agent: String) -> String {
        switch agent {
        case "claude": "Claude"
        case "codex": "Codex"
        default: agent
        }
    }

    /// The tab that shows requests of `agent`, if one is assigned.
    static func tab(forAgent agent: String) -> IslandTab? {
        allCases.first { $0.agent == agent }
    }
}
