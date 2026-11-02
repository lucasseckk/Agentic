import AgenticCore
import SwiftUI

/// The island inside the panel: collapsed around the notch, expanded with tabs.
struct IslandView: View {
    @Bindable var model: IslandModel
    // Redraw tab titles and contents when the assignment changes in the settings.
    @AppStorage("tab.agent1") private var agent1 = "claude"
    @AppStorage("tab.agent2") private var agent2 = "codex"
    @AppStorage(CustomAgent.defaultsKey) private var customAgents = Data()
    @AppStorage(TabArrangement.orderKey) private var tabOrder = ""
    @AppStorage(TabArrangement.hiddenKey) private var hiddenTabs = ""

    private var arrangement: TabArrangement { TabArrangement(orderValue: tabOrder, hiddenValue: hiddenTabs) }

    /// Hidden agent tabs still appear while their agent waits for an answer.
    private var tabsShownAnyway: Set<IslandTab> {
        Set(model.hub.pendingRequests.map { IslandTab.tab(forAgent: $0.session.agent) })
    }

    /// The selected tab, or the first visible one if it was hidden.
    private var currentTab: IslandTab { arrangement.tab(for: model.selectedTab, showing: tabsShownAnyway) }

    private var shoulderRadius: CGFloat {
        if model.layout.isFloating { return 0 }
        return model.isExpanded || model.showsMenu ? Theme.Metrics.expandedShoulderRadius : Theme.Metrics.collapsedShoulderRadius
    }

    private var bottomRadius: CGFloat {
        if model.isExpanded { return Theme.Metrics.expandedBottomRadius }
        return model.showsMenu ? Theme.Metrics.menuBottomRadius : Theme.Metrics.collapsedBottomRadius
    }

    /// The island body plus the shoulders that blend into the menu bar.
    private var size: CGSize {
        let body = if model.isExpanded {
            CGSize(width: model.layout.expandedRect.width - 2 * shoulderRadius, height: model.layout.expandedRect.height)
        } else if model.showsMenu {
            CGSize(width: model.layout.menuRect.width - 2 * shoulderRadius, height: model.layout.menuRect.height)
        } else {
            model.layout.collapsedRect(showsSides: model.showsSides).size
        }
        return CGSize(width: body.width + 2 * shoulderRadius, height: body.height)
    }

    var body: some View {
        ZStack(alignment: .top) {
            islandShape

            if model.isExpanded {
                expandedContent
                    .padding(.top, model.layout.notch.height + 6)
                    .padding([.horizontal, .bottom], Theme.Metrics.contentPadding)
                    .padding(.horizontal, shoulderRadius)
                    .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .top)))
                notchRowButton
                    .padding(.trailing, Theme.Metrics.contentPadding + shoulderRadius)
                    .frame(height: model.layout.notch.height)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .transition(.opacity)
            } else if model.showsMenu, let oldest = model.hub.pendingRequests.first {
                RequestMenu(
                    request: oldest,
                    count: model.hub.pendingRequests.count,
                    onDecision: { model.hub.respond(to: oldest, with: $0) },
                    onOpen: {
                        model.selectedTab = IslandTab.tab(forAgent: oldest.session.agent)
                        model.isExpanded = true
                    }
                )
                .id(oldest.id)
                .modifier(MenuPlacement(notchHeight: model.layout.notch.height, shoulderRadius: shoulderRadius))
            } else if model.showsMenu, let meeting = model.meetingAlert {
                MeetingMenu(
                    alert: meeting,
                    onOpenEvent: { model.calendarService.open($0) },
                    onDismiss: { model.meetingService.dismiss(meeting) }
                )
                .id(meeting.id)
                .modifier(MenuPlacement(notchHeight: model.layout.notch.height, shoulderRadius: shoulderRadius))
            } else if model.showsMenu, let pullRequest = model.pullRequestNotice {
                PullRequestMenu(
                    pullRequest: pullRequest,
                    onMerge: { try await model.githubService.merge(pullRequest) },
                    onDismiss: { model.githubService.dismiss(pullRequest) }
                )
                    .id(pullRequest.id)
                    .modifier(MenuPlacement(notchHeight: model.layout.notch.height, shoulderRadius: shoulderRadius))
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
        .animation(Theme.Animations.island, value: model.showsMenu)
        .preferredColorScheme(.dark)
        .environment(model)
    }

    /// Left: status pill. Right: the waiting agent's figure, which displaces the music
    /// wave while a request waits.
    private var collapsedSides: some View {
        HStack(spacing: 0) {
            StatusPill(status: model.hub.tracker.islandStatus)
                .frame(width: model.layout.earWidth)
            Spacer(minLength: 0)
            Group {
                if let oldest = model.hub.pendingRequests.first {
                    RequestIndicator(oldest: oldest, count: model.hub.pendingRequests.count)
                        .id(oldest.id)
                } else if model.musicService.isPlaying {
                    MusicWaveView()
                        .transition(.opacity)
                }
            }
            .frame(width: model.layout.earWidth)
        }
    }

    /// At the notch the island grows out of the menu bar; on other screens it floats
    /// below it as a pill.
    @ViewBuilder
    private var islandShape: some View {
        if model.layout.isFloating {
            RoundedRectangle(
                cornerRadius: model.isExpanded ? Theme.Metrics.expandedBottomRadius : size.height / 2, style: .continuous
            )
            .fill(Theme.Colors.background)
        } else {
            NotchShape(shoulderRadius: shoulderRadius, bottomRadius: bottomRadius)
                .fill(Theme.Colors.background)
                .mask { featherMask }
        }
    }

    /// Fades the collapsed island's sides and bottom so it blends into a bright menu bar.
    /// The mask reaches above the top edge, so the island stays solid at the screen edge.
    private var featherMask: some View {
        let feather = model.isExpanded || model.showsMenu ? 0 : model.islandStyle.feather
        return NotchShape(shoulderRadius: shoulderRadius, bottomRadius: bottomRadius)
            .fill(.black)
            .padding(.horizontal, feather)
            .padding(.bottom, feather)
            .padding(.top, -2 * feather)
            .blur(radius: feather)
    }

    private var expandedContent: some View {
        VStack(spacing: Theme.Metrics.sectionSpacing) {
            TabBar(
                tabs: arrangement.visibleTabs(showing: tabsShownAnyway),
                selection: Binding(get: { currentTab }, set: { model.selectedTab = $0 }),
                counter: counter(for:)
            )

            TabPlaceholder(tab: currentTab)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// Agent tabs count their sessions, yellow while one of them waits for an answer; GitHub
    /// counts unread entries. Only these tabs have counters (PO decision, #40).
    private func counter(for tab: IslandTab) -> (value: Int, color: Color)? {
        if tab == .github {
            let unread = model.githubService.unreadCount
            return unread > 0 ? (unread, Theme.Colors.accent) : nil
        }
        guard tab.isAgentTab else { return nil }
        let sessions = model.hub.tracker.sessions(where: tab.shows(agent:))
        guard !sessions.isEmpty else { return nil }
        let waiting = sessions.contains { $0.status == .waiting }
        return (sessions.count, waiting ? Theme.Colors.statusYellow : Theme.Colors.textTertiary)
    }

    /// Top right on the notch row: the gear in Home (in GitHub and Ablage while Home is
    /// hidden), the hook refresh in Claude and Codex tabs.
    @ViewBuilder
    private var notchRowButton: some View {
        let tab = currentTab
        if tab == .home || (!tab.isAgentTab && arrangement.isHidden(.home)) {
            SettingsGearButton()
        } else if tab.isAgentTab, let agent = tab.agent, let dialect = HookMaintenance.dialect(forAgent: agent) {
            HookRefreshButton(dialect: dialect, maintenance: model.hookMaintenance)
        }
    }
}

/// Places request menu and merge notice below the notch.
private struct MenuPlacement: ViewModifier {
    let notchHeight: CGFloat
    let shoulderRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(.top, notchHeight + 4)
            .padding(.horizontal, Theme.Metrics.menuPadding + shoulderRadius)
            .padding(.bottom, Theme.Metrics.menuPadding - 4)
            .frame(maxHeight: .infinity, alignment: .top)
            .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .top)))
    }
}

private struct TabPlaceholder: View {
    let tab: IslandTab

    var body: some View {
        switch tab {
        case .agent1, .agent2:
            if let agent = tab.agent {
                AgentTabView(tab: tab, agent: agent)
            }
        case .github:
            GitHubView()
        case .shelf:
            ShelfView()
        case .home:
            HomeView()
        }
    }
}

/// Placeholder for tabs whose content is still being built.
private struct ComingSoon: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(Theme.Fonts.title)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(detail)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
