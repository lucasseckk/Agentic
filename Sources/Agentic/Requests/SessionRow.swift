import AgenticCore
import SwiftUI

/// One session in an agent tab: status dot, project, what it does, how long it runs.
/// A click brings its terminal window to the front.
struct SessionRow: View {
    let session: SessionState

    var body: some View {
        Button {
            TerminalFocus.focus(session.info)
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 6, height: 6)
                Text(projectName)
                    .font(Theme.Fonts.title)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 12)
                Text(statusText)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(runtime(now: context.date))
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.textTertiary)
                        .monospacedDigit()
                }
                .frame(minWidth: 36, alignment: .trailing)
            }
            .frame(height: Theme.Metrics.rowHeight)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Terminal-Fenster nach vorne holen")
    }

    private var projectName: String {
        let name = URL(filePath: session.info.cwd).lastPathComponent
        return name.isEmpty || name == "/" ? session.info.agent : name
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
        case .working: session.lastAction.map { "Läuft: \($0)" } ?? "Arbeitet"
        case .waiting: "Wartet auf dich"
        case .timedOut: "Keine Antwort – wartet im Terminal"
        }
    }

    private func runtime(now: Date) -> String {
        let seconds = max(0, now.timeIntervalSince(session.startedAt))
        guard seconds >= 60 else { return "neu" }
        return Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }
}
