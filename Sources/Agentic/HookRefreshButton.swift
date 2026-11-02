import AgenticCore
import SwiftUI

/// Top right in an agent tab, like the gear in Home: checks the agent's hooks and updates
/// them if they are outdated. Without installed hooks it opens the settings.
struct HookRefreshButton: View {
    let dialect: HookDialect
    let maintenance: HookMaintenance
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button {
            if maintenance.refresh(dialect) == .notInstalled {
                NSApp.activate()
                openSettings()
            }
            Task {
                try? await Task.sleep(for: .seconds(2.5))
                maintenance.clearOutcome(dialect)
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: Theme.Metrics.iconSize))
                .foregroundStyle(color)
                .contentTransition(.symbolEffect(.replace))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private var outcome: HookMaintenance.Outcome? { maintenance.lastOutcome[dialect] }

    private var symbol: String {
        switch outcome {
        case .current, .updated: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle.fill"
        case .notInstalled, nil: "arrow.triangle.2.circlepath"
        }
    }

    private var color: Color {
        switch outcome {
        case .current, .updated: Theme.Colors.statusGreen
        case .failed: Theme.Colors.statusRed
        case .notInstalled, nil: Theme.Colors.textSecondary
        }
    }

    private var help: String {
        let name = IslandTab.displayName(ofAgent: dialect.agent)
        return switch outcome {
        case .current: "\(name)-Hooks sind aktuell"
        case .updated where dialect == .codex: "Codex-Hooks aktualisiert – in Codex /hooks erneut vertrauen, falls Codex danach fragt"
        case .updated: "\(name)-Hooks aktualisiert"
        case .failed(let message): "Aktualisieren fehlgeschlagen: \(message)"
        case .notInstalled, nil: "\(name)-Hooks prüfen und aktualisieren"
        }
    }
}
