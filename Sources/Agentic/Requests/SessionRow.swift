import AgenticCore
import SwiftUI

/// One session in an agent tab as a card: status dot, the agent's figure, project with
/// status capsule and runtime, below it the current action. A click brings its terminal
/// window to the front.
struct SessionRow: View {
    let session: SessionState

    var body: some View {
        Button {
            TerminalFocus.focus(session.info)
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(statusColor)
                    .frame(width: Theme.Metrics.sessionDotSize, height: Theme.Metrics.sessionDotSize)
                SessionFigure(agent: session.info.agent, status: session.status)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 8) {
                        Text(session.info.displayName)
                            .font(Theme.Fonts.title)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .lineLimit(1)
                        statusBadge
                        Spacer(minLength: 8)
                        TimelineView(.periodic(from: .now, by: 30)) { context in
                            Text(runtime(now: context.date))
                                .font(Theme.Fonts.body)
                                .foregroundStyle(Theme.Colors.textTertiary)
                                .monospacedDigit()
                        }
                    }
                    Text(actionText)
                        .font(Theme.Fonts.mono)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .padding(.horizontal, Theme.Metrics.cardPadding)
            .padding(.vertical, Theme.Metrics.cardPadding - 3)
            .background(Theme.Colors.cardFill, in: .rect(cornerRadius: Theme.Metrics.cardRadius))
            .opacity(session.status == .idle ? 0.6 : 1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Terminal-Fenster nach vorne holen")
    }

    private var statusBadge: some View {
        Text(statusText)
            .font(Theme.Fonts.caption)
            .foregroundStyle(statusColor)
            .padding(.horizontal, 7)
            .frame(height: Theme.Metrics.badgeHeight)
            .background(statusColor.opacity(0.15), in: .capsule)
            .fixedSize()
    }

    private var statusColor: Color {
        switch session.status {
        case .idle: Theme.Colors.statusGray
        case .working: Theme.Colors.statusGreen
        case .waiting: Theme.Colors.statusYellow
        case .timedOut: Theme.Colors.statusRed
        }
    }

    private var statusText: String {
        switch session.status {
        case .idle: "Fertig"
        case .working: "Arbeitet"
        case .waiting: "Wartet auf dich"
        case .timedOut: "Timeout"
        }
    }

    private var actionText: String {
        switch session.status {
        case .idle: session.lastAction.map { "Zuletzt: \($0)" } ?? "Bereit"
        case .working: session.lastAction ?? "Denkt nach …"
        case .waiting: session.lastAction ?? "Anfrage offen"
        case .timedOut: "Keine Antwort – wartet im Terminal"
        }
    }

    private func runtime(now: Date) -> String {
        let seconds = max(0, now.timeIntervalSince(session.startedAt))
        guard seconds >= 60 else { return "neu" }
        return Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }
}

/// The agent's pixel figure in a session card: walks while the agent works, hops while
/// it waits, stomps after a timeout and stands still when done. Custom agents get their
/// initial in the agent colour.
private struct SessionFigure: View {
    let agent: String
    let status: SessionStatus

    private static let pixelSize: CGFloat = 2

    var body: some View {
        Group {
            if let figure = PixelFigure.forAgent(agent) {
                if status == .idle {
                    PixelCanvas(pixels: figure.frame(stage: .happy, step: 0), colors: figure.palette, pixelSize: Self.pixelSize)
                } else {
                    // Only animated sessions redraw; 0.15 s matches the figures' slowest steps.
                    TimelineView(.periodic(from: .now, by: 0.15)) { context in
                        animated(figure, step: Int(context.date.timeIntervalSinceReferenceDate / 0.15))
                    }
                }
            } else {
                initial
            }
        }
        .frame(width: CGFloat(PixelFigure.width) * Self.pixelSize, height: CGFloat(PixelFigure.height) * Self.pixelSize + 4)
    }

    private func animated(_ figure: PixelFigure, step: Int) -> some View {
        let stage: EscalationStage = switch status {
        case .working: .leaving
        case .waiting, .idle: .happy
        case .timedOut: .angry
        }
        // Stomping and walking every other step reads calmer than the request figure.
        let frameStep = stage == .happy ? step : step / 2
        let hop: CGFloat = stage == .happy ? [0, 1, -3, -2][frameStep % 4] * Self.pixelSize : 0
        // The walk is borrowed from the leaving stage but keeps the calm colours.
        return PixelCanvas(
            pixels: figure.frame(stage: stage, step: frameStep),
            colors: status == .timedOut ? figure.angryPalette : figure.palette,
            pixelSize: Self.pixelSize
        )
        .offset(y: hop)
    }

    private var initial: some View {
        let color = CustomAgent.saved.first { $0.id == agent }?.swiftUIColor ?? Theme.Colors.statusGray
        return Text(IslandTab.displayName(ofAgent: agent).prefix(1).uppercased())
            .font(Theme.Fonts.caption)
            .foregroundStyle(Theme.Colors.textPrimary)
            .frame(width: 18, height: 18)
            .background(color, in: .rect(cornerRadius: 5))
    }
}
