import AgenticCore
import SwiftUI

/// A short notice in the menu below the notch that a pull request was merged (#54).
/// A click opens it in the browser; on its own it goes away after a few seconds.
struct MergeNoticeView: View {
    let merge: MergeNotice
    let onDismiss: () -> Void

    private static let shownFor: Duration = .seconds(6)

    var body: some View {
        Button {
            NSWorkspace.shared.open(merge.url)
            onDismiss()
        } label: {
            HStack(spacing: Theme.Metrics.rowSpacing) {
                Image(systemName: "arrow.triangle.merge")
                    .font(.system(size: Theme.Metrics.iconSize, weight: .semibold))
                    .foregroundStyle(Theme.Colors.mergePurple)
                    .frame(width: 40, height: 40)
                    .background(Theme.Colors.fill, in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(merge.title)
                        .font(Theme.Fonts.title)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                    Text("Gemergt in \(merge.repository)")
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .task(id: merge.id) {
            try? await Task.sleep(for: Self.shownFor)
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }
}
