import AgenticCore
import SwiftUI

/// Which agent each agent tab shows, chosen in the settings. By default Agent 1 is
/// Claude and Agent 2 is Codex. Agents without a tab appear in Agent 1.
extension IslandTab {
    var agent: String? {
        guard let key = agentDefaultsKey, let standard = defaultAgent else { return nil }
        let value = UserDefaults.standard.string(forKey: key)?.trimmingCharacters(in: .whitespaces) ?? ""
        return value.isEmpty ? standard : value
    }

    /// Defaults key of the tab's agent, e.g. "tab.agent1".
    var agentDefaultsKey: String? {
        isAgentTab ? "tab.\(rawValue)" : nil
    }

    var defaultAgent: String? {
        switch self {
        case .agent1: "claude"
        case .agent2: "codex"
        case .github, .shelf, .home: nil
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
        default: CustomAgent.saved.first { $0.id == agent }?.name ?? agent
        }
    }

    /// The tab that shows `agent`: the one it is assigned to, else Agent 1, so no
    /// request goes unseen.
    static func tab(forAgent agent: String) -> IslandTab {
        allCases.first { $0.agent == agent } ?? .agent1
    }

    func shows(agent: String) -> Bool {
        isAgentTab && Self.tab(forAgent: agent) == self
    }
}

extension CustomAgent {
    static var saved: [CustomAgent] {
        decode(UserDefaults.standard.data(forKey: defaultsKey))
    }

    static func save(_ agents: [CustomAgent]) {
        UserDefaults.standard.set(encode(agents), forKey: defaultsKey)
    }

    var swiftUIColor: Color {
        rgb.map { Color(red: $0.red, green: $0.green, blue: $0.blue) } ?? Theme.Colors.statusYellow
    }
}
