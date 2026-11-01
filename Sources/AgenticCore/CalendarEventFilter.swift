import Foundation

/// Pure filtering rules for the selected calendar day.
public enum CalendarEventFilter {
    public static func includes(
        startDate: Date,
        endDate: Date,
        calendarIdentifier: String,
        selectedDate: Date,
        now: Date,
        hiddenCalendarIdentifiers: Set<String>,
        calendar: Calendar = .current
    ) -> Bool {
        let startOfDay = calendar.startOfDay(for: selectedDate)
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else { return false }
        return !hiddenCalendarIdentifiers.contains(calendarIdentifier)
            && endDate > startOfDay
            && startDate < endOfDay
            && (!calendar.isDate(selectedDate, inSameDayAs: now) || endDate > now)
    }
}
