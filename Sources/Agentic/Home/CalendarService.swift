import AgenticCore
import AppKit
import EventKit
import Foundation
import Observation

/// Loads the visible calendar events for the selected day.
@MainActor
@Observable
final class CalendarService: NSObject {
    static let hiddenCalendarIDsKey = "calendar.hiddenCalendarIDs"

    private(set) var events: [EKEvent] = []
    /// Today's events that have not ended yet, for the Home tab's counter.
    private(set) var todayEventCount = 0
    private(set) var authorizationStatus = EKEventStore.authorizationStatus(for: .event)
    private(set) var selectedDate = Calendar.current.startOfDay(for: Date())
    private(set) var today = Calendar.current.startOfDay(for: Date())

    /// One store for the app; the settings list its calendars too.
    static let eventStore = EKEventStore()
    @ObservationIgnored private var eventStore: EKEventStore { Self.eventStore }

    override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self, selector: #selector(reloadFromNotification), name: .EKEventStoreChanged, object: eventStore
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(dayChanged), name: .NSCalendarDayChanged, object: nil
        )
        // The calendar selection in the settings.
        NotificationCenter.default.addObserver(
            self, selector: #selector(reloadFromNotification), name: UserDefaults.didChangeNotification, object: nil
        )
        Task { await requestAccess() }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    var hasFullAccess: Bool {
        authorizationStatus == .fullAccess
    }

    func select(_ date: Date) {
        selectedDate = Calendar.current.startOfDay(for: date)
        reload()
    }

    func open(_ event: EKEvent) {
        var components = URLComponents()
        components.scheme = "ical"
        components.host = "ekevent"
        components.path = "/\(Self.linkDateFormatter.string(from: event.startDate))/\(event.calendarItemIdentifier)"
        components.queryItems = [
            URLQueryItem(name: "method", value: "show"),
            URLQueryItem(name: "options", value: "more"),
        ]
        if let url = components.url {
            NSWorkspace.shared.open(url)
        }
    }

    func openPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") else { return }
        NSWorkspace.shared.open(url)
    }

    private func requestAccess() async {
        _ = try? await eventStore.requestFullAccessToEvents()
        reload()
    }

    @objc nonisolated private func reloadFromNotification() {
        Task { @MainActor [weak self] in self?.reload() }
    }

    @objc nonisolated private func dayChanged() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let selectedToday = Calendar.current.isDate(self.selectedDate, inSameDayAs: self.today)
            self.today = Calendar.current.startOfDay(for: Date())
            if selectedToday {
                self.selectedDate = self.today
            }
            self.reload()
        }
    }

    /// Also called when the island opens, so the counter drops events that ended meanwhile.
    func reload() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        guard hasFullAccess else {
            events = []
            todayEventCount = 0
            return
        }
        let now = Date()
        events = visibleEvents(on: selectedDate, now: now)
        todayEventCount = Calendar.current.isDate(selectedDate, inSameDayAs: now)
            ? events.count
            : visibleEvents(on: now, now: now).count
    }

    private func visibleEvents(on day: Date, now: Date) -> [EKEvent] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: day)
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else { return [] }
        let hiddenCalendarIDs = Set(UserDefaults.standard.stringArray(forKey: Self.hiddenCalendarIDsKey) ?? [])
        let predicate = eventStore.predicateForEvents(withStart: startOfDay, end: endOfDay, calendars: nil)
        return eventStore.events(matching: predicate)
            .filter {
                CalendarEventFilter.includes(
                    startDate: $0.startDate,
                    endDate: $0.endDate,
                    calendarIdentifier: $0.calendar.calendarIdentifier,
                    selectedDate: startOfDay,
                    now: now,
                    hiddenCalendarIdentifiers: hiddenCalendarIDs,
                    calendar: calendar
                )
            }
            .sorted {
                $0.isAllDay == $1.isAllDay ? $0.startDate < $1.startDate : $0.isAllDay
            }
    }

    private static let linkDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        return formatter
    }()
}
