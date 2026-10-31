import AgenticCore
import SwiftUI

/// The island inside the panel: collapsed around the notch, expanded with tabs.
struct IslandView: View {
    @Bindable var model: IslandModel

    private var size: CGSize {
        model.isExpanded ? model.layout.expandedRect.size : model.layout.collapsedRect.size
    }

    private var cornerRadius: CGFloat {
        model.isExpanded ? 28 : 12
    }

    var body: some View {
        ZStack(alignment: .top) {
            UnevenRoundedRectangle(bottomLeadingRadius: cornerRadius, bottomTrailingRadius: cornerRadius, style: .continuous)
                .fill(.black)

            if model.isExpanded {
                expandedContent
                    .padding(.top, model.layout.notch.height + 6)
                    .padding([.horizontal, .bottom], 20)
                    .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .top)))
            }
        }
        .frame(width: size.width, height: size.height)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.spring(duration: 0.35, bounce: 0.2), value: model.isExpanded)
        .preferredColorScheme(.dark)
    }

    private var expandedContent: some View {
        VStack(spacing: 14) {
            Picker("Tab", selection: $model.selectedTab) {
                ForEach(IslandTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            TabPlaceholder(tab: model.selectedTab)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct TabPlaceholder: View {
    let tab: IslandTab

    var body: some View {
        switch tab {
        case .agent1, .agent2:
            ContentUnavailableView("Keine Sessions", systemImage: "terminal", description: Text("Hier erscheinen die laufenden Sessions von \(tab.title)."))
        case .home:
            ContentUnavailableView("Home", systemImage: "music.note", description: Text("Hier erscheinen bald Musik und Termine."))
        }
    }
}
