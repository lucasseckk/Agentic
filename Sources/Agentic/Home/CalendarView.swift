import EventKit
import SwiftUI

/// Calendar in the island's round style: a swipeable strip of day circles and the
/// selected day's events as rounded cards.
struct CalendarView: View {
    let service: CalendarService

    private static let dayCircleSize: CGFloat = 28
    private static let cardRadius: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.rowSpacing) {
            if service.hasFullAccess {
                ScrollViewReader { proxy in
                    VStack(alignment: .leading, spacing: Theme.Metrics.rowSpacing) {
                        header(proxy)
                        dayStrip
                    }
                    .onAppear { proxy.scrollTo(service.selectedDate, anchor: .center) }
                }
                if service.events.isEmpty {
                    emptyDay
                } else {
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 8) {
                            ForEach(service.events, id: \.occurrenceID) { event in
                                eventCard(event)
                            }
                        }
                    }
                    .scrollIndicators(.never)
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
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Month on the left, a way back to today on the right.
    private func header(_ proxy: ScrollViewProxy) -> some View {
        HStack {
            Text(service.selectedDate.formatted(.dateTime.month(.wide)))
                .font(Theme.Fonts.month)
                .foregroundStyle(Theme.Colors.textPrimary)
            Spacer()
            if !Calendar.current.isDate(service.selectedDate, inSameDayAs: service.today) {
                Button {
                    withAnimation(Theme.Animations.standard) {
                        service.select(service.today)
                        proxy.scrollTo(service.today, anchor: .center)
                    }
                } label: {
                    Label("Heute", systemImage: "arrow.uturn.backward")
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.accent)
                        .padding(.horizontal, Theme.Metrics.capsulePadding)
                        .frame(height: Theme.Metrics.capsuleHeight - 4)
                        .background(Theme.Colors.accent.opacity(0.15), in: .capsule)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
    }

    /// Day circles: today filled in accent, the selected day as a ring, past days dimmed.
    private var dayStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 6) {
                ForEach(days, id: \.self) { date in
                    Button {
                        withAnimation(Theme.Animations.standard) { service.select(date) }
                    } label: {
                        VStack(spacing: 4) {
                            Text(date.formatted(.dateTime.weekday(.narrow)).uppercased())
                                .font(Theme.Fonts.caption)
                                .foregroundStyle(Theme.Colors.textTertiary)
                            dayCircle(date)
                        }
                    }
                    .buttonStyle(.plain)
                    .id(date)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .frame(height: Self.dayCircleSize + 20)
    }

    private func dayCircle(_ date: Date) -> some View {
        let calendar = Calendar.current
        let isToday = calendar.isDate(date, inSameDayAs: service.today)
        let isSelected = calendar.isDate(date, inSameDayAs: service.selectedDate)
        return Text(date.formatted(.dateTime.day()))
            .font(Theme.Fonts.title)
            .monospacedDigit()
            .foregroundStyle(isToday ? Theme.Colors.textPrimary : dayColor(date))
            .frame(width: Self.dayCircleSize, height: Self.dayCircleSize)
            .background {
                if isToday {
                    Circle().fill(Theme.Colors.accent)
                } else if isSelected {
                    Circle().fill(Theme.Colors.fill)
                }
            }
            .overlay {
                if isSelected && !isToday {
                    Circle().strokeBorder(Theme.Colors.textPrimary.opacity(0.6), lineWidth: 1.5)
                }
            }
            .contentShape(.circle)
    }

    private func eventCard(_ event: EKEvent) -> some View {
        Button {
            service.open(event)
        } label: {
            HStack(spacing: Theme.Metrics.rowSpacing) {
                Circle()
                    .fill(Color(nsColor: event.calendar.color))
                    .frame(width: 8, height: 8)
                Text(event.isAllDay ? "ganztägig" : event.startDate.formatted(date: .omitted, time: .shortened))
                    .font(Theme.Fonts.body)
                    .monospacedDigit()
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                    .frame(width: 60, alignment: .leading)
                Text(event.title)
                    .font(Theme.Fonts.title)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.Metrics.capsulePadding)
            .frame(height: Theme.Metrics.rowHeight + 4)
            .background(Theme.Colors.fill.opacity(0.7), in: .rect(cornerRadius: Self.cardRadius, style: .continuous))
            .contentShape(.rect(cornerRadius: Self.cardRadius))
        }
        .buttonStyle(.plain)
    }

    private var emptyDay: some View {
        HStack(spacing: Theme.Metrics.rowSpacing) {
            Image(systemName: "sun.max")
                .foregroundStyle(Theme.Colors.statusYellow)
            Text(Calendar.current.isDate(service.selectedDate, inSameDayAs: service.today)
                 ? "Heute nichts mehr geplant" : "Keine Termine")
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Theme.Metrics.rowHeight + 4)
        .background(Theme.Colors.fill.opacity(0.7), in: .rect(cornerRadius: Self.cardRadius, style: .continuous))
    }

    private var days: [Date] {
        (-14...14).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: service.today) }
    }

    private func dayColor(_ date: Date) -> Color {
        if Calendar.current.isDate(date, inSameDayAs: service.today) {
            Theme.Colors.accent
        } else if Calendar.current.isDate(date, inSameDayAs: service.selectedDate) {
            Theme.Colors.textPrimary
        } else if date < service.today {
            Theme.Colors.textTertiary
        } else {
            Theme.Colors.textSecondary
        }
    }
}

private extension EKEvent {
    var occurrenceID: String {
        "\(calendarItemIdentifier)-\(startDate.timeIntervalSinceReferenceDate)"
    }
}
