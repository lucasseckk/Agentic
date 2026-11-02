import EventKit
import SwiftUI

/// Compact calendar list for the home tab.
struct CalendarView: View {
    let service: CalendarService

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.rowSpacing) {
            if service.hasFullAccess {
                dayPicker
                if service.events.isEmpty {
                    Text("Keine Termine")
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.textTertiary)
                } else {
                    ScrollView(.vertical) {
                        LazyVStack(spacing: Theme.Metrics.rowSpacing) {
                            ForEach(service.events, id: \.occurrenceID) { event in
                                eventRow(event)
                            }
                        }
                    }
                }
            } else {
                VStack(spacing: Theme.Metrics.rowSpacing) {
                    Text("Kein Kalenderzugriff")
                        .font(Theme.Fonts.title)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Button("Datenschutzeinstellungen öffnen") {
                        service.openPrivacySettings()
                    }
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.accent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var dayPicker: some View {
        ScrollViewReader { proxy in
            HStack(spacing: Theme.Metrics.rowSpacing) {
                Text(service.selectedDate.formatted(.dateTime.month(.abbreviated)))
                    .font(Theme.Fonts.month)
                    .foregroundStyle(Theme.Colors.textPrimary)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: Theme.Metrics.rowSpacing) {
                        ForEach(days, id: \.self) { date in
                            Button {
                                withAnimation(Theme.Animations.standard) {
                                    service.select(date)
                                    proxy.scrollTo(date, anchor: .center)
                                }
                            } label: {
                                VStack(spacing: 2) {
                                    Text(date.formatted(.dateTime.weekday(.narrow)).uppercased())
                                        .font(Theme.Fonts.caption)
                                    Text(date.formatted(.dateTime.day()))
                                        .font(Theme.Fonts.title)
                                }
                                .foregroundStyle(dayColor(date))
                            }
                            .buttonStyle(.plain)
                            .id(date)
                        }
                    }
                }
                .frame(height: 36)

                if !Calendar.current.isDate(service.selectedDate, inSameDayAs: service.today) {
                    Button("↶ Heute") {
                        service.select(service.today)
                        withAnimation(Theme.Animations.standard) {
                            proxy.scrollTo(service.today, anchor: .center)
                        }
                    }
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.accent)
                    .padding(.horizontal, Theme.Metrics.capsulePadding)
                    .frame(height: Theme.Metrics.capsuleHeight)
                    .background(Theme.Colors.accent.opacity(0.15), in: .capsule)
                    .buttonStyle(.plain)
                }
            }
            .onAppear { proxy.scrollTo(service.selectedDate, anchor: .center) }
        }
    }

    private func eventRow(_ event: EKEvent) -> some View {
        Button {
            service.open(event)
        } label: {
            HStack(spacing: Theme.Metrics.rowSpacing) {
                Rectangle()
                    .fill(Color(nsColor: event.calendar.color))
                    .frame(width: 3, height: 16)
                Text(event.isAllDay ? "ganztägig" : event.startDate.formatted(date: .omitted, time: .shortened))
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                    .frame(width: 78, alignment: .leading)
                Text(event.title)
                    .font(Theme.Fonts.title)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, minHeight: Theme.Metrics.rowHeight, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var days: [Date] {
        (-14...14).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: service.today) }
    }

    private func dayColor(_ date: Date) -> Color {
        if Calendar.current.isDate(date, inSameDayAs: service.today) {
            Theme.Colors.accent
        } else if Calendar.current.isDate(date, inSameDayAs: service.selectedDate) {
            Theme.Colors.textPrimary
        } else {
            Theme.Colors.textTertiary
        }
    }
}

private extension EKEvent {
    var occurrenceID: String {
        "\(calendarItemIdentifier)-\(startDate.timeIntervalSinceReferenceDate)"
    }
}
