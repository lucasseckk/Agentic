/// The tabs of the expanded island.
public enum IslandTab: String, CaseIterable, Identifiable, Sendable {
    case agent1
    case agent2
    case github
    case shelf
    case home

    public var id: String { rawValue }

    /// The two tabs that show an agent's sessions and requests.
    public var isAgentTab: Bool { self == .agent1 || self == .agent2 }

    public var title: String {
        switch self {
        case .agent1: "Agent 1"
        case .agent2: "Agent 2"
        case .github: "GitHub"
        case .shelf: "Ablage"
        case .home: "Home"
        }
    }
}
