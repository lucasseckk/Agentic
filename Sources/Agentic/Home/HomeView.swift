import SwiftUI

/// Music and calendar content of the home tab.
struct HomeView: View {
    var body: some View {
        HStack(spacing: 16) {
            ContentUnavailableView("Musik", systemImage: "music.note")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            CalendarView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
