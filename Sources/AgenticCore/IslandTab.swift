/// The tabs of the expanded island.
public enum IslandTab: String, CaseIterable, Identifiable, Sendable {
    case agent1
    case agent2
    case home

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .agent1: "Agent 1"
        case .agent2: "Agent 2"
        case .home: "Home"
        }
    }
}
