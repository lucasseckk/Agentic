import AgenticCore
import SwiftUI

/// A new pull request in the menu below the notch, like an agent request (#71): open it,
/// merge it after a second confirmation, or dismiss it.
struct PullRequestMenu: View {
    let pullRequest: PullRequestNotice
    let onMerge: () async throws -> Void
    let onDismiss: () -> Void

    private enum Phase: Equatable {
        case asking, confirming, merging, merged
        case failed(String)
    }

    @State private var phase = Phase.asking

    var body: some View {
        HStack(spacing: Theme.Metrics.rowSpacing) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.Fonts.title)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(isFailed ? Theme.Colors.statusRed : Theme.Colors.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            actions
                .fixedSize()
        }
        .animation(Theme.Animations.standard, value: phase)
    }

    private var title: String {
        phase == .confirming ? "#\(pullRequest.number) wirklich mergen?" : "#\(pullRequest.number) \(pullRequest.title)"
    }

    private var subtitle: String {
        switch phase {
        case .asking: "Neuer PR in \(pullRequest.repository)"
        case .confirming: "Squash-Merge, danach wird der Branch gelöscht"
        case .merging: "Wird gemergt …"
        case .merged: "Gemergt in \(pullRequest.repository)"
        case .failed(let message): message
        }
    }

    private var isFailed: Bool {
        if case .failed = phase { true } else { false }
    }

    private var icon: some View {
        Image(systemName: phase == .merged ? "checkmark" : "arrow.triangle.pull")
            .font(.system(size: Theme.Metrics.iconSize, weight: .semibold))
            .foregroundStyle(phase == .merged ? Theme.Colors.mergePurple : Theme.Colors.statusGreen)
            .frame(width: 40, height: 40)
            .background(Theme.Colors.fill, in: .circle)
    }

    @ViewBuilder
    private var actions: some View {
        HStack(spacing: 6) {
            switch phase {
            case .asking, .failed:
                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.fill))
                .help("Ausblenden")
                Button("Anzeigen") {
                    NSWorkspace.shared.open(pullRequest.url)
                    onDismiss()
                }
                .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.fill))
                if !isFailed {
                    Button("Mergen") { phase = .confirming }
                        .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.accent))
                }
            case .confirming:
                Button("Abbrechen") { phase = .asking }
                    .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.fill))
                Button("Ja, mergen") { merge() }
                    .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.mergePurple))
            case .merging:
                ProgressView()
                    .controlSize(.small)
            case .merged:
                EmptyView()
            }
        }
    }

    private func merge() {
        phase = .merging
        Task {
            do {
                try await onMerge()
                phase = .merged
                try? await Task.sleep(for: .seconds(2))
                onDismiss()
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }
}
