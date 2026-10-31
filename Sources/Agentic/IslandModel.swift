import AgenticCore
import Observation

@MainActor
@Observable
final class IslandModel {
    var layout: IslandLayout
    var isExpanded = false
    var selectedTab: IslandTab = .home

    init(layout: IslandLayout) {
        self.layout = layout
    }
}
