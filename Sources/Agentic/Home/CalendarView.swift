import AgenticCore
import EventKit
import SwiftUI

/// Calendar in the island's round style: month abbreviation and a swipeable strip of day
/// circles in one row, the selected day's events as rounded cards below (#55).
struct CalendarView: View {
    let service: CalendarService

    private static let dayCircleSize: CGFloat = 28
    private static let cardRadius: CGFloat = 14
    private static let monthWidth: CGFloat = 50

    /// Month of the days in view; follows the swipe across month boundaries.
    @State private var visibleMonth: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.rowSpacing) {
            if service.hasFullAccess {
                ScrollViewReader { proxy in
                    HStack(alignment: .bottom, spacing: Theme.Metrics.rowSpacing) {
                        Text(CalendarStrip.monthAbbreviation(of: visibleMonth ?? service.selectedDate))
                            .font(Theme.Fonts.month)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .frame(width: Self.monthWidth, alignment: .leading)
                            .contentTransition(.numericText())
                            .animation(Theme.Animations.standard, value: visibleMonth)
                            .padding(.bottom, 2)
                        dayStrip
                        todayButton(proxy)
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

    /// Back to today, at the right edge; dimmed while today is selected and in view.
    private func todayButton(_ proxy: ScrollViewProxy) -> some View {
        let isAtToday = Calendar.current.isDate(service.selectedDate, inSameDayAs: service.today)
            && Calendar.current.isDate(visibleMonth ?? service.today, equalTo: service.today, toGranularity: .month)
        return Button {
            withAnimation(Theme.Animations.standard) {
                service.select(service.today)
                proxy.scrollTo(service.today, anchor: .center)
            }
        } label: {
            // Labelled like the weekdays above the day circles, in the arrow's colour.
            let color = isAtToday ? Theme.Colors.textTertiary : Theme.Colors.accent
            VStack(spacing: 3) {
                Text("Heute")
                    .font(Theme.Fonts.caption)
                    .foregroundStyle(color)
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: Theme.Metrics.iconSize - 2, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: Self.dayCircleSize, height: Self.dayCircleSize)
                    .background((isAtToday ? Theme.Colors.fill : Theme.Colors.accent.opacity(0.15)), in: .circle)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Zurück zu heute")
    }

    /// Day circles: today filled in accent, the selected day as a ring, past days dimmed.
    private var dayStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 4) {
                ForEach(CalendarStrip.days(around: service.today), id: \.self) { date in
                    Button {
                        withAnimation(Theme.Animations.standard) { service.select(date) }
                    } label: {
                        VStack(spacing: 3) {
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
        .onScrollTargetVisibilityChange(idType: Date.self, threshold: 0.6) { visible in
            visibleMonth = CalendarStrip.visibleMonth(of: visible)
        }
        .frame(height: Self.dayCircleSize + 18)
        .mask(LinearGradient(
            stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.06),
                    .init(color: .black, location: 0.94), .init(color: .clear, location: 1)],
            startPoint: .leading, endPoint: .trailing
        ))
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
