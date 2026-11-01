import AgenticCore
import Foundation

/// Which agent each agent tab shows. Chosen in the settings later (#13); until then
/// Agent 1 is Claude and Agent 2 is Codex.
extension IslandTab {
    var agent: String? {
        switch self {
        case .agent1: UserDefaults.standard.string(forKey: "tab.agent1") ?? "claude"
        case .agent2: UserDefaults.standard.string(forKey: "tab.agent2") ?? "codex"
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
