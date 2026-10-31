import Foundation

/// Pure filtering rules for the calendar events shown in the island.
public enum CalendarEventFilter {
    public static func includes(
        startDate: Date,
        endDate: Date,
        calendarIdentifier: String,
        now: Date,
        hiddenCalendarIdentifiers: Set<String>,
        calendar: Calendar = .current
    ) -> Bool {
        let startOfToday = calendar.startOfDay(for: now)
        guard let endOfTomorrow = calendar.date(byAdding: .day, value: 2, to: startOfToday) else { return false }
        return !hiddenCalendarIdentifiers.contains(calendarIdentifier)
            && endDate > now
            && endDate > startOfToday
            && startDate < endOfTomorrow
    }
}
