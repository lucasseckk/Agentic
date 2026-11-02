import AgenticCore
import Testing

struct TabArrangementTests {
    @Test func defaultsToAllTabsInTheirOrder() {
        let arrangement = TabArrangement(orderValue: nil, hiddenValue: nil)
        #expect(arrangement.visibleTabs() == IslandTab.allCases)
    }

    @Test func readsStoredValuesAndCompletesMissingTabs() {
        let arrangement = TabArrangement(orderValue: "home,github,unknown,home", hiddenValue: "shelf")
        #expect(arrangement.order == [.home, .github, .agent1, .agent2, .shelf])
        #expect(arrangement.visibleTabs() == [.home, .github, .agent1, .agent2])
        #expect(TabArrangement(orderValue: arrangement.orderValue, hiddenValue: arrangement.hiddenValue) == arrangement)
    }

    @Test func keepsOneTabVisible() {
        var arrangement = TabArrangement()
        for tab in IslandTab.allCases { arrangement.setHidden(tab, true) }
        #expect(arrangement.visibleTabs() == [.home])
        let stored = TabArrangement(orderValue: nil, hiddenValue: "agent1,agent2,github,shelf,home")
        #expect(stored.visibleTabs() == [.agent1])
    }

    @Test func hiddenSelectionFallsBackToFirstVisibleTab() {
        let arrangement = TabArrangement(order: [.github, .home, .agent1, .agent2, .shelf], hidden: [.home])
        #expect(arrangement.tab(for: .home) == .github)
        #expect(arrangement.tab(for: .shelf) == .shelf)
    }

    @Test func waitingAgentShowsItsHiddenTab() {
        let arrangement = TabArrangement(hidden: [.agent2])
        #expect(!arrangement.visibleTabs().contains(.agent2))
        #expect(arrangement.visibleTabs(showing: [.agent2]) == IslandTab.allCases)
        #expect(arrangement.tab(for: .agent2, showing: [.agent2]) == .agent2)
    }

    @Test func movesLikeListDragAndDrop() {
        var arrangement = TabArrangement()
        arrangement.move(fromOffsets: [4], toOffset: 0)
        #expect(arrangement.order == [.home, .agent1, .agent2, .github, .shelf])
        arrangement.move(fromOffsets: [0], toOffset: 5)
        #expect(arrangement.order == [.agent1, .agent2, .github, .shelf, .home])
        arrangement.move(fromOffsets: [0], toOffset: 2)
        #expect(arrangement.order == [.agent2, .agent1, .github, .shelf, .home])
    }
}
