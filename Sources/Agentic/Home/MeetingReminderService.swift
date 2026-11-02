import AgenticCore
import AppKit
import EventKit
import Observation

/// Watches the calendar for events that are due and offers them below the notch (#76).
@MainActor
@Observable
final class MeetingReminderService {
    /// A due event as the menu shows it.
    struct Alert: Identifiable {
        let id: String
        let event: EKEvent
        let joinURL: URL?
    }

    private(set) var pending: [Alert] = []
    @ObservationIgnored private var announced: Set<String> = []
    @ObservationIgnored private var timer: Timer?
    /// Events fetched for the coming minutes, so the 5 s tick does not query the calendar (#86).
    @ObservationIgnored private var cachedEvents: [EKEvent] = []
    @ObservationIgnored private var cachedUntil = Date.distantPast
    @ObservationIgnored private var cachedLead: TimeInterval?
    @ObservationIgnored private var storeObserver: NSObjectProtocol?
    /// How far ahead one calendar query reaches beyond the reminder window.
    private static let cacheAhead: TimeInterval = 120

    init() {
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer?.tolerance = 1
        storeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: CalendarService.eventStore, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.cachedUntil = .distantPast }
        }
        check()
        if ProcessInfo.processInfo.environment["AGENTIC_TEST_MEETING"] == "1" { showTestMeeting() }
    }

    /// `AGENTIC_TEST_MEETING=1` shows a made-up Teams meeting that is never saved, to check
    /// the menu without touching the calendar.
    private func showTestMeeting() {
        let event = EKEvent(eventStore: CalendarService.eventStore)
        event.title = "Test-Meeting"
        event.startDate = .now
        event.endDate = .now.addingTimeInterval(30 * 60)
        event.calendar = CalendarService.eventStore.defaultCalendarForNewEvents
        event.location = "https://teams.microsoft.com/l/meetup-join/test"
        pending.append(Alert(id: "test", event: event, joinURL: MeetingLink.find(in: [event.location])))
    }

    func dismiss(_ alert: Alert) {
        pending.removeAll { $0.id == alert.id }
    }

    private func check() {
        let setting = MeetingReminderLead(rawValue: UserDefaults.standard.string(forKey: MeetingReminderLead.defaultsKey) ?? "")
            ?? .standard
        guard let lead = setting.lead, EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }
        let now = Date.now
        if cachedLead != lead || now.addingTimeInterval(lead + MeetingReminder.shownFor) > cachedUntil {
            refreshCache(now: now, lead: lead)
        }
        let hidden = Set(UserDefaults.standard.stringArray(forKey: CalendarService.hiddenCalendarIDsKey) ?? [])
        let events = cachedEvents.filter { !hidden.contains($0.calendar.calendarIdentifier) }
        let byID = Dictionary(events.map { (Self.id(of: $0), $0) }, uniquingKeysWith: { first, _ in first })
        let candidates = byID.map { MeetingReminder.Candidate(id: $0.key, startDate: $0.value.startDate, isAllDay: $0.value.isAllDay) }
        for due in MeetingReminder.due(candidates, now: now, lead: lead, announced: announced) {
            guard let event = byID[due.id] else { continue }
            announced.insert(due.id)
            pending.append(Alert(
                id: due.id, event: event,
                joinURL: MeetingLink.find(in: [event.url?.absoluteString, event.location, event.notes])
            ))
        }
    }

    /// Fetches events starting from a minute back (ones already due) until a little past the
    /// reminder window, so the next queries are needed only every couple of minutes.
    private func refreshCache(now: Date, lead: TimeInterval) {
        let store = CalendarService.eventStore
        cachedUntil = now.addingTimeInterval(lead + MeetingReminder.shownFor + Self.cacheAhead)
        cachedLead = lead
        let predicate = store.predicateForEvents(
            withStart: now.addingTimeInterval(-MeetingReminder.shownFor), end: cachedUntil, calendars: nil
        )
        cachedEvents = store.events(matching: predicate)
    }

    /// One occurrence of an event, so a repeating meeting is announced every time.
    private static func id(of event: EKEvent) -> String {
        "\(event.calendarItemIdentifier)-\(event.startDate.timeIntervalSinceReferenceDate)"
    }
}
