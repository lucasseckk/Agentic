import AgenticCore
import SwiftUI

/// The island inside the panel: collapsed around the notch, expanded with tabs.
struct IslandView: View {
    @Bindable var model: IslandModel

    private var shoulderRadius: CGFloat {
        model.isExpanded ? Theme.Metrics.expandedShoulderRadius : Theme.Metrics.collapsedShoulderRadius
    }

    private var bottomRadius: CGFloat {
        model.isExpanded ? Theme.Metrics.expandedBottomRadius : Theme.Metrics.collapsedBottomRadius
    }

    /// The island body plus the shoulders that blend into the menu bar.
    private var size: CGSize {
        let body = model.isExpanded
            ? CGSize(width: model.layout.expandedRect.width - 2 * shoulderRadius, height: model.layout.expandedRect.height)
            : model.layout.collapsedRect(showsSides: model.showsSides).size
        return CGSize(width: body.width + 2 * shoulderRadius, height: body.height)
    }

    var body: some View {
        ZStack(alignment: .top) {
            NotchShape(shoulderRadius: shoulderRadius, bottomRadius: bottomRadius)
                .fill(Theme.Colors.background)

            if model.isExpanded {
                expandedContent
                    .padding(.top, model.layout.notch.height + 6)
                    .padding([.horizontal, .bottom], Theme.Metrics.contentPadding)
                    .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .top)))
            } else if model.showsSides {
                collapsedSides
                    .padding(.horizontal, shoulderRadius)
                    .frame(height: model.layout.notch.height)
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(Theme.Animations.island, value: model.isExpanded)
        .preferredColorScheme(.dark)
        .environment(model)
    }

    /// Left: status pill. Right: waiting requests, later the figure (#9) or music wave (#11).
    private var collapsedSides: some View {
        HStack(spacing: 0) {
            StatusPill(status: model.hub.tracker.islandStatus)
                .frame(width: IslandLayout.earWidth)
            Spacer(minLength: 0)
            Group {
                if !model.hub.pendingRequests.isEmpty {
                    RequestIndicator(count: model.hub.pendingRequests.count)
                }
            }
            .frame(width: IslandLayout.earWidth)
        }
    }

    private var expandedContent: some View {
        VStack(spacing: 14) {
            Picker("Tab", selection: $model.selectedTab) {
                ForEach(IslandTab.allCases) { tab in
                    Text(tab.displayTitle).tag(tab)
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
            if let agent = tab.agent {
                AgentTabView(agent: agent)
            }
        case .home:
            ContentUnavailableView("Home", systemImage: "music.note", description: Text("Hier erscheinen bald Musik und Termine."))
        }
    }
}
