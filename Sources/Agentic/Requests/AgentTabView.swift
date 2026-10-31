import AgenticCore
import SwiftUI

/// Content of an agent tab: its waiting requests, oldest first.
/// The session list below them follows with #10.
struct AgentTabView: View {
    let agent: String
    @Environment(IslandModel.self) private var model

    var body: some View {
        let requests = model.hub.requests(forAgent: agent)
        if requests.isEmpty {
            Text("Keine offenen Anfragen von \(IslandTab.displayName(ofAgent: agent))")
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
