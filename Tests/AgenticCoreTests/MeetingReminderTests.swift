import AgenticCore
import Foundation
import Testing

struct MeetingReminderTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func candidate(_ id: String, offset: TimeInterval = 0, allDay: Bool = false) -> MeetingReminder.Candidate {
        .init(id: id, startDate: start.addingTimeInterval(offset), isAllDay: allDay)
    }

    @Test func dueAtStartForOneMinute() {
        let events = [candidate("a")]
        #expect(MeetingReminder.due(events, now: start.addingTimeInterval(-1), lead: 0, announced: []).isEmpty)
        #expect(MeetingReminder.due(events, now: start, lead: 0, announced: []).map(\.id) == ["a"])
        #expect(MeetingReminder.due(events, now: start.addingTimeInterval(59), lead: 0, announced: []).map(\.id) == ["a"])
        #expect(MeetingReminder.due(events, now: start.addingTimeInterval(60), lead: 0, announced: []).isEmpty)
    }

    @Test func leadMovesTheReminderForward() {
        let events = [candidate("a")]
        #expect(MeetingReminder.due(events, now: start.addingTimeInterval(-300), lead: 300, announced: []).map(\.id) == ["a"])
        #expect(MeetingReminder.due(events, now: start, lead: 300, announced: []).isEmpty)
    }

    @Test func skipsAllDayAndAnnouncedOldestFirst() {
        let events = [candidate("late", offset: 30), candidate("allDay", allDay: true), candidate("early"), candidate("seen")]
        let due = MeetingReminder.due(events, now: start.addingTimeInterval(40), lead: 0, announced: ["seen"])
        #expect(due.map(\.id) == ["early", "late"])
    }

    @Test func findsTeamsZoomAndMeetLinks() {
        let teams = "Microsoft Teams-Besprechung\nJetzt teilnehmen: <https://teams.microsoft.com/l/meetup-join/19%3ameeting_abc%40thread.v2/0?context=x>"
        #expect(MeetingLink.find(in: [nil, "Raum 2", teams])?.host() == "teams.microsoft.com")
        #expect(MeetingLink.find(in: ["https://uni-hamburg.zoom.us/j/123456789?pwd=abc"])?.host() == "uni-hamburg.zoom.us")
        #expect(MeetingLink.find(in: ["Link: https://meet.google.com/abc-defg-hij."])?.absoluteString == "https://meet.google.com/abc-defg-hij")
    }

    @Test func ignoresOtherLinks() {
        #expect(MeetingLink.find(in: ["Agenda: https://example.com/notes", "https://notzoom.us/j/1"]) == nil)
    }
}
