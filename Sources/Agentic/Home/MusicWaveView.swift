import SwiftUI

/// Animated bars shown beside the collapsed island while music plays. Each bar swings
/// at its own calm pace, roughly once per second.
struct MusicWaveView: View {
    /// Angular speed per bar in radians per second (one swing every 1–1.4 s).
    private static let speeds: [Double] = [5.2, 6.3, 4.6, 5.8, 4.9]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            HStack(spacing: 2) {
                ForEach(Self.speeds.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Theme.Colors.textPrimary)
                        .frame(width: 2, height: height(for: index, at: context.date))
                }
            }
            .frame(height: 14)
        }
    }

    private func height(for index: Int, at date: Date) -> CGFloat {
        let phase = date.timeIntervalSinceReferenceDate * Self.speeds[index] + Double(index) * 1.3
        return 4 + (sin(phase) + 1) / 2 * 10
    }
}
