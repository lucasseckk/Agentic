import AgenticCore
import SwiftUI

/// Content of an agent tab: waiting requests on top, then all sessions of the agent.
/// Agent 1 also lists agents that have no tab of their own.
struct AgentTabView: View {
    let tab: IslandTab
    let agent: String
    @Environment(IslandModel.self) private var model

    var body: some View {
        let requests = model.hub.pendingRequests.filter { tab.shows(agent: $0.session.agent) }
        let sessions = model.hub.tracker.sessions(where: tab.shows(agent:))
        if requests.isEmpty && sessions.isEmpty {
            Text("Keine laufenden Sessions von \(IslandTab.displayName(ofAgent: agent))")
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textTertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(spacing: Theme.Metrics.sectionSpacing) {
                    ForEach(requests) { request in
                        RequestCard(
                            request: request,
                            isEditingReason: Binding(
                                get: { model.editingReasonFor == request.id },
                                set: { model.editingReasonFor = $0 ? request.id : nil }
                            ),
                            onDecision: { decision in
                                model.editingReasonFor = nil
                                model.hub.respond(to: request, with: decision)
                            }
                        )
                    }
                    VStack(spacing: Theme.Metrics.cardSpacing) {
                        ForEach(sessions) { session in
                            SessionRow(session: session)
                        }
                    }
                }
            }
            .scrollIndicators(.never)
        }
    }
}

/// Right side of the collapsed island while requests wait: the escalating figure of
/// the oldest request, plus the number of waiting requests.
struct RequestIndicator: View {
    let oldest: PermissionRequest
    let count: Int

    var body: some View {
        HStack(spacing: 2) {
            EscalatingFigure(agent: oldest.session.agent, since: oldest.date, pixelSize: 1.5)
            if count > 1 {
                Text("\(count)")
                    .font(Theme.Fonts.caption)
                    .foregroundStyle(Theme.Colors.textPrimary)
            }
        }
    }
}
