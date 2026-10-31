import EventKit
import SwiftUI

/// Compact calendar list for the home tab.
struct CalendarView: View {
    @State private var service = CalendarService()

    var body: some View {
        Group {
            if service.hasFullAccess {
                if service.events.isEmpty {
                    ContentUnavailableView("Keine Termine", systemImage: "calendar")
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            section("Heute", events: todayEvents)
                            section("Morgen", events: tomorrowEvents)
                        }
                    }
                }
            } else {
                VStack(spacing: 8) {
                    Text("Kein Kalenderzugriff")
                        .font(.headline)
                    Button("Datenschutzeinstellungen öffnen") {
                        service.openPrivacySettings()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func section(_ title: String, events: [EKEvent]) -> some View {
        if !events.isEmpty {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            ForEach(events, id: \.eventIdentifier) { event in
                Button {
                    service.open(event)
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color(nsColor: event.calendar.color))
                            .frame(width: 7, height: 7)
                        Text(event.isAllDay ? "ganztägig" : event.startDate.formatted(date: .omitted, time: .shortened))
                            .foregroundStyle(.secondary)
                            .frame(width: 58, alignment: .leading)
                        Text(event.title)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .font(.caption)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var startOfTomorrow: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))!
    }

    private var todayEvents: [EKEvent] {
        service.events.filter { $0.startDate < startOfTomorrow }
    }

    private var tomorrowEvents: [EKEvent] {
        service.events.filter { $0.startDate >= startOfTomorrow }
    }
}
