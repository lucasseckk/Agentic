import Foundation

/// The swipeable day strip in the Home tab (#55): which days it holds and which month
/// its label names.
public enum CalendarStrip {
    /// About two months back and four ahead, so neighbouring months are reachable.
    public static let daysBefore = 62
    public static let daysAfter = 120

    public static func days(around today: Date, calendar: Calendar = .current) -> [Date] {
        let start = calendar.startOfDay(for: today)
        return (-daysBefore...daysAfter).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// The month of the strip's visible days: that of the middle one, so the label switches
    /// once most of the strip shows the next month.
    public static func visibleMonth(of visibleDays: [Date]) -> Date? {
        let sorted = visibleDays.sorted()
        return sorted.isEmpty ? nil : sorted[sorted.count / 2]
    }

    /// The month in three letters without a dot: Okt, Nov, Mär.
    public static func monthAbbreviation(of date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        var calendar = calendar
        calendar.locale = locale
        let month = calendar.component(.month, from: date)
        let name = calendar.standaloneMonthSymbols[month - 1]
        return String(name.prefix(3)).capitalized(with: locale)
    }
}
