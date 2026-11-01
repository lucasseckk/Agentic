import Foundation
import Testing
@testable import AgenticCore

struct CalendarEventFilterTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: 31, hour: 12))!
    }

    @Test func todayIncludesOnlyRemainingEvents() {
        #expect(includes(startHour: 13, endHour: 14))
        #expect(includes(startDay: -1, startHour: 9, endHour: 13))
        #expect(!includes(startHour: 9, endHour: 10))
    }

    @Test func selectedDayIncludesAllIntersectingEvents() {
        #expect(includes(selectedDay: -1, startDay: -1, startHour: 9, endDay: -1, endHour: 10))
        #expect(includes(selectedDay: 1, startDay: 0, startHour: 22, endDay: 1, endHour: 2))
        #expect(!includes(selectedDay: 1, startHour: 13, endHour: 14))
    }

    @Test func excludesHiddenCalendars() {
        #expect(!includes(startHour: 13, endHour: 14, hiddenCalendarIdentifiers: ["work"]))
    }

    private func includes(
        selectedDay: Int = 0,
        startDay: Int = 0,
        startHour: Int,
        endDay: Int = 0,
        endHour: Int,
        hiddenCalendarIdentifiers: Set<String> = []
    ) -> Bool {
        CalendarEventFilter.includes(
            startDate: calendar.date(byAdding: .hour, value: startDay * 24 + startHour - 12, to: now)!,
            endDate: calendar.date(byAdding: .hour, value: endDay * 24 + endHour - 12, to: now)!,
            calendarIdentifier: "work",
            selectedDate: calendar.date(byAdding: .day, value: selectedDay, to: now)!,
            now: now,
            hiddenCalendarIdentifiers: hiddenCalendarIdentifiers,
            calendar: calendar
        )
    }
}
