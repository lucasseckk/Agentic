import SwiftUI

/// Music and calendar content of the home tab: music 35 %, calendar 65 % (#64).
struct HomeView: View {
    @Environment(IslandModel.self) private var model

    private static let musicShare: CGFloat = 0.35

    var body: some View {
        GeometryReader { geometry in
            let spacing = Theme.Metrics.rowSpacing
            let content = geometry.size.width - 2 * spacing - 1
            HStack(spacing: spacing) {
                MusicView(service: model.musicService)
                    .frame(width: content * Self.musicShare)
                Rectangle()
                    .fill(Theme.Colors.fill)
                    .frame(width: 1)
                CalendarView(service: model.calendarService)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxHeight: .infinity)
        }
    }
}
