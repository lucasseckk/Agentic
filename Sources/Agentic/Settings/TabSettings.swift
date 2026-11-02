import AgenticCore
import SwiftUI

/// Order and visibility of the island's tabs (#56).
struct TabSettings: View {
    @AppStorage(TabArrangement.orderKey) private var tabOrder = ""
    @AppStorage(TabArrangement.hiddenKey) private var hiddenTabs = ""
    // Redraw the agent tab names when the assignment changes.
    @AppStorage("tab.agent1") private var agent1 = "claude"
    @AppStorage("tab.agent2") private var agent2 = "codex"
    @State private var customAgents = CustomAgent.saved

    private var arrangement: TabArrangement { TabArrangement(orderValue: tabOrder, hiddenValue: hiddenTabs) }

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(arrangement.order) { tab in
                        row(tab)
                    }
                    .onMove { source, destination in
                        update { $0.move(fromOffsets: Array(source), toOffset: destination) }
                    }
                }
                .frame(height: CGFloat(IslandTab.allCases.count) * 36 + 4)
                .help("Ausgeblendete Agent-Tabs erscheinen, solange ihr Agent wartet. Ein Tab bleibt immer sichtbar.")
            } header: {
                Text("Reihenfolge")
            } footer: {
                Text("Ziehen zum Sortieren, Häkchen zum Ein- und Ausblenden.")
            }
            Section {
                AgentPicker(title: "Agent 1", systemImage: "1.circle", agent: $agent1, customAgents: customAgents)
                AgentPicker(title: "Agent 2", systemImage: "2.circle", agent: $agent2, customAgents: customAgents)
            } header: {
                Text("Agent-Tabs")
            } footer: {
                Text(agent1 == agent2 ? "Beide Tabs zeigen denselben Agent." : "Agents ohne eigenen Tab erscheinen in Agent 1.")
            }
        }
        .onAppear { customAgents = CustomAgent.saved }
        .formStyle(.grouped)
        .frame(height: 510)
    }

    private func row(_ tab: IslandTab) -> some View {
        let isLastVisible = !arrangement.isHidden(tab) && arrangement.visibleTabs().count == 1
        return HStack {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.tertiary)
            Text(tab.displayTitle)
            Spacer()
            Toggle("Anzeigen", isOn: Binding(
                get: { !arrangement.isHidden(tab) },
                set: { isShown in update { $0.setHidden(tab, !isShown) } }
            ))
            .labelsHidden()
            .disabled(isLastVisible)
        }
        .frame(height: 28)
    }

    private func update(_ change: (inout TabArrangement) -> Void) {
        var arrangement = arrangement
        change(&arrangement)
        tabOrder = arrangement.orderValue
        hiddenTabs = arrangement.hiddenValue
    }
}
