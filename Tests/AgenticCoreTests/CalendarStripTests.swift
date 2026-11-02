import AgenticCore
import Foundation
import Testing

struct CalendarStripTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()
    private let german = Locale(identifier: "de_DE")

    private func date(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day))!
    }

    @Test func abbreviatesMonthsToThreeLetters() {
        #expect(CalendarStrip.monthAbbreviation(of: date(11, 2), calendar: calendar, locale: german) == "Nov")
        #expect(CalendarStrip.monthAbbreviation(of: date(10, 30), calendar: calendar, locale: german) == "Okt")
        #expect(CalendarStrip.monthAbbreviation(of: date(3, 1), calendar: calendar, locale: german) == "Mär")
        #expect(CalendarStrip.monthAbbreviation(of: date(6, 1), calendar: calendar, locale: german) == "Jun")
    }

    @Test func visibleMonthFollowsTheMiddleDay() {
        let endOfOctober = [date(10, 29), date(10, 30), date(10, 31), date(11, 1), date(11, 2)]
        #expect(CalendarStrip.visibleMonth(of: endOfOctober) == date(10, 31))
        let intoNovember = [date(11, 2), date(10, 31), date(11, 1), date(11, 3), date(11, 4)]
        #expect(calendar.component(.month, from: CalendarStrip.visibleMonth(of: intoNovember)!) == 11)
        #expect(CalendarStrip.visibleMonth(of: []) == nil)
    }

    @Test func stripReachesNeighbouringMonths() {
        let days = CalendarStrip.days(around: date(11, 2), calendar: calendar)
        #expect(days.count == CalendarStrip.daysBefore + CalendarStrip.daysAfter + 1)
        #expect(days.first! < date(10, 1))
        #expect(days.last! > date(12, 31))
        #expect(days.contains(date(11, 2)))
    }
}
