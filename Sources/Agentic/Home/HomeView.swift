import SwiftUI

/// Music and calendar content of the home tab.
struct HomeView: View {
    @Environment(IslandModel.self) private var model

    var body: some View {
        HStack(spacing: Theme.Metrics.rowSpacing) {
            MusicView(service: model.musicService)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Rectangle()
                .fill(Theme.Colors.fill)
                .frame(width: 1)
            CalendarView(service: model.calendarService)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
