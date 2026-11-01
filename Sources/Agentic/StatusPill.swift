import AgenticCore
import SwiftUI

/// The dot left of the notch with the most urgent state of all sessions.
struct StatusPill: View {
    let status: IslandStatus

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: Theme.Metrics.statusPillSize, height: Theme.Metrics.statusPillSize)
            .shadow(color: status == .idle ? .clear : color.opacity(0.6), radius: 3)
            .animation(Theme.Animations.standard, value: status)
            .accessibilityLabel(label)
    }

    private var color: Color {
        switch status {
        case .idle: Theme.Colors.statusGray
        case .working: Theme.Colors.statusGreen
        case .waiting: Theme.Colors.statusYellow
        case .timedOut: Theme.Colors.statusRed
        }
    }

    private var label: String {
        switch status {
        case .idle: "Kein Agent aktiv"
        case .working: "Agent arbeitet"
        case .waiting: "Anfrage wartet"
        case .timedOut: "Anfrage abgelaufen"
        }
    }
}
