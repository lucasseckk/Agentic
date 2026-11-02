import AgenticCore
import EventKit
import SwiftUI

/// A due calendar event in the menu below the notch (#76): stays for a minute, without
/// animation, with a button to join the meeting or open the event.
struct MeetingMenu: View {
    let alert: MeetingReminderService.Alert
    let onOpenEvent: (EKEvent) -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: Theme.Metrics.rowSpacing) {
            Image(systemName: alert.joinURL == nil ? "calendar" : "video.fill")
                .font(.system(size: Theme.Metrics.iconSize, weight: .semibold))
                .foregroundStyle(Color(nsColor: alert.event.calendar.color))
                .frame(width: 40, height: 40)
                .background(Theme.Colors.fill, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(alert.event.title)
                    .font(Theme.Fonts.title)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.fill))
                .help("Ausblenden")
                if let joinURL = alert.joinURL {
                    Button("Beitreten") {
                        NSWorkspace.shared.open(joinURL)
                        onDismiss()
                    }
                    .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.accent))
                } else {
                    Button("Öffnen") {
                        onOpenEvent(alert.event)
                        onDismiss()
                    }
                    .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.fill))
                }
            }
            .fixedSize()
        }
        .task(id: alert.id) {
            try? await Task.sleep(for: .seconds(MeetingReminder.shownFor))
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }

    private var subtitle: String {
        let start = alert.event.startDate!
        let time = "\(start.formatted(date: .omitted, time: .shortened))–\(alert.event.endDate.formatted(date: .omitted, time: .shortened))"
        let minutes = Int((start.timeIntervalSinceNow / 60).rounded())
        return minutes > 0 ? "In \(minutes) Min. · \(time)" : "Jetzt · \(time)"
    }
}
