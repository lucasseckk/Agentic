import AgenticCore
import SwiftUI

/// The small menu below the notch for the oldest waiting request: the agent's figure in
/// a ring that runs down with the answer time, what it wants, and the answers (#53).
struct RequestMenu: View {
    let request: PermissionRequest
    let count: Int
    let onDecision: (PermissionDecision) -> Void
    /// Opens the whole island at the request, e.g. for a reason.
    let onOpen: () -> Void

    private static let ringSize: CGFloat = 40

    var body: some View {
        HStack(spacing: Theme.Metrics.rowSpacing) {
            countdownRing
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.Fonts.title)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(request.isQuestion ? Theme.Fonts.body : Theme.Fonts.mono)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    // What "Immer" would store, visible before the button or shortcut is used.
                    if let scope = request.alwaysAllowScope {
                        Text("Immer: \(scope)")
                            .font(Theme.Fonts.caption)
                            .foregroundStyle(Theme.Colors.textTertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(scope)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            if count > 1 {
                Text("+\(count - 1)")
                    .font(Theme.Fonts.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .padding(.horizontal, 6)
                    .frame(height: 18)
                    .background(Theme.Colors.fill, in: .capsule)
            }
            answers
        }
    }

    private var title: String {
        request.isQuestion
            ? "\(request.projectName) fragt"
            : "\(request.projectName) möchte \(request.title) verwenden"
    }

    private var subtitle: String? {
        request.isQuestion ? (request.detail ?? request.title) : request.detail
    }

    /// The figure escalates, the ring empties with the remaining answer time and changes
    /// colour with the figure's stage.
    private var countdownRing: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let timeout = AgenticDefaults.requestTimeout
            let remaining = request.remainingTime(timeout: timeout, now: context.date)
            let fraction = timeout > 0 ? Double(remaining) / Double(timeout) : 0
            ZStack {
                Circle().fill(Theme.Colors.fill)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(ringColor(EscalationStage(elapsed: context.date.timeIntervalSince(request.date), timeout: timeout)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.5), value: fraction)
                EscalatingFigure(agent: request.session.agent, since: request.date, pixelSize: 2)
            }
            .frame(width: Self.ringSize, height: Self.ringSize)
            .help(Text(Duration.seconds(remaining), format: .time(pattern: .minuteSecond)))
        }
    }

    /// In step with the figure: green, yellow and red for one minute each at 180 s.
    private func ringColor(_ stage: EscalationStage) -> Color {
        switch stage {
        case .happy: Theme.Colors.statusGreen
        case .impatient: Theme.Colors.statusYellow
        case .angry, .leaving: Theme.Colors.statusRed
        }
    }

    @ViewBuilder
    private var answers: some View {
        HStack(spacing: 6) {
            if request.isQuestion {
                let shown = Array(request.options.prefix(3).enumerated())
                ForEach(shown, id: \.offset) { index, option in
                    Button(option) { onDecision(.choose(index)) }
                        .buttonStyle(CapsuleButtonStyle(background: index == 0 ? Theme.Colors.accent : Theme.Colors.fill))
                }
                if request.options.count > shown.count {
                    Button("Mehr …", action: onOpen)
                        .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.fill))
                }
            } else {
                Button("Nein") { onDecision(.deny) }
                    .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.fill))
                if request.alwaysAllowScope != nil {
                    Button("Immer") { onDecision(.allowAlways) }
                        .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.fill))
                }
                Button("Ja") { onDecision(.allow) }
                    .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.accent))
            }
        }
        .fixedSize()
    }
}
