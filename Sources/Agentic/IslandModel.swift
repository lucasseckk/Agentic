import AgenticCore
import Observation

@MainActor
@Observable
final class IslandModel {
    var layout: IslandLayout
    var isExpanded = false
    /// True while the collapsed island shows content beside the notch (pill, wave, figure).
    var showsSides = false
    var selectedTab: IslandTab = .home

    init(layout: IslandLayout) {
        self.layout = layout
    }
}
