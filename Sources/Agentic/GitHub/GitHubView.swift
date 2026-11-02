import AgenticCore
import AppKit
import SwiftUI

/// Recent notifications, reviews, assignments, mentions, and authored pull requests.
struct GitHubView: View {
    let service: GitHubService

    var body: some View {
        Group {
            if let message = service.message {
                Text(message)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textTertiary)
            } else if service.items.isEmpty, service.isLoading {
                ProgressView()
                    .controlSize(.small)
            } else if service.items.isEmpty {
                Text("Keine GitHub-Einträge")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textTertiary)
            } else {
                ScrollView {
                    LazyVStack(spacing: Theme.Metrics.rowSpacing) {
                        ForEach(service.items) { item in
                            row(item)
                        }
                    }
                }
                .scrollIndicators(.never)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await service.refreshPeriodically() }
    }

    private func row(_ item: GitHubFeedItem) -> some View {
        Button {
            NSWorkspace.shared.open(item.url)
        } label: {
            HStack(spacing: Theme.Metrics.rowSpacing) {
                Image(systemName: symbol(for: item.kind))
                    .font(Theme.Fonts.body)
                    .foregroundStyle(item.isUnread ? Theme.Colors.accent : Theme.Colors.textSecondary)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(Theme.Fonts.title)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                    HStack {
                        Text(item.repository)
                        Spacer(minLength: Theme.Metrics.rowSpacing)
                        Text(item.updatedAt.formatted(.relative(presentation: .named)))
                    }
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.title), \(item.repository)")
    }

    private func symbol(for kind: GitHubFeedItem.Kind) -> String {
        switch kind {
        case .pullRequest: "arrow.triangle.branch"
        case .issue: "exclamationmark.circle"
        case .mention: "at"
        case .notification: "bell"
        }
    }
}
