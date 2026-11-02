import AgenticCore
import SwiftUI

/// Text-pill tabs with counters, as in docs/design.md (Aufgeklappt: Rahmen).
struct TabBar: View {
    /// The visible tabs in the order from the settings.
    let tabs: [IslandTab]
    @Binding var selection: IslandTab
    /// Counter shown after a tab's name and its colour; nil hides it.
    let counter: (IslandTab) -> (value: Int, color: Color)?

    @Namespace private var selectionNamespace

    var body: some View {
        HStack(spacing: 6) {
            ForEach(tabs) { tab in
                Button {
                    withAnimation(Theme.Animations.standard) { selection = tab }
                } label: {
                    HStack(spacing: 5) {
                        Text(tab.displayTitle)
                        if let counter = counter(tab) {
                            Text("\(counter.value)")
                                .foregroundStyle(counter.color)
                                .monospacedDigit()
                        }
                    }
                    .font(Theme.Fonts.tab)
                    .foregroundStyle(selection == tab ? Theme.Colors.textPrimary : Theme.Colors.textTertiary)
                    .padding(.horizontal, Theme.Metrics.capsulePadding)
                    .frame(height: Theme.Metrics.capsuleHeight)
                    .background {
                        if selection == tab {
                            Capsule()
                                .fill(Theme.Colors.fill)
                                .matchedGeometryEffect(id: "selection", in: selectionNamespace)
                        }
                    }
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}
