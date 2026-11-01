import AgenticCore
import SwiftUI

/// Content of an agent tab: waiting requests on top, then all sessions of the agent.
struct AgentTabView: View {
    let agent: String
    @Environment(IslandModel.self) private var model

    var body: some View {
        let requests = model.hub.requests(forAgent: agent)
        let sessions = model.hub.tracker.sessions(forAgent: agent)
        if requests.isEmpty && sessions.isEmpty {
            Text("Keine laufenden Sessions von \(IslandTab.displayName(ofAgent: agent))")
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textTertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(spacing: 14) {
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
                    VStack(spacing: 0) {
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

/// Right side of the collapsed island while requests wait. The escalating pixel
/// figure replaces the dot with #9.
struct RequestIndicator: View {
    let count: Int

    var body: some View {
        HStack(spacing: 3) {
            Circle()
                .fill(Theme.Colors.statusYellow)
                .frame(width: Theme.Metrics.statusPillSize, height: Theme.Metrics.statusPillSize)
                .phaseAnimator([1.0, 0.4]) { dot, opacity in dot.opacity(opacity) }
            if count > 1 {
                Text("\(count)")
                    .font(Theme.Fonts.caption)
                    .foregroundStyle(Theme.Colors.textPrimary)
            }
        }
    }
}
