import SwiftUI

/// Animated bars shown beside the collapsed island while music plays.
struct MusicWaveView: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1)) { context in
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Theme.Colors.textPrimary)
                        .frame(width: 2, height: height(for: index, at: context.date))
                }
            }
            .frame(height: 14)
        }
    }

    private func height(for index: Int, at date: Date) -> CGFloat {
        4 + abs(sin(date.timeIntervalSinceReferenceDate * 7 + Double(index) * 1.3)) * 10
    }
}
