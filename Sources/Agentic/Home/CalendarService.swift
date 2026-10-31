import AgenticCore
import AppKit
import EventKit
import Foundation
import Observation

/// Loads the visible calendar events for today and tomorrow.
@MainActor
@Observable
final class CalendarService: NSObject {
    static let hiddenCalendarIDsKey = "calendar.hiddenCalendarIDs"

    private(set) var events: [EKEvent] = []
    private(set) var authorizationStatus = EKEventStore.authorizationStatus(for: .event)

    @ObservationIgnored private let eventStore = EKEventStore()

    override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self, selector: #selector(reloadFromNotification), name: .EKEventStoreChanged, object: eventStore
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(reloadFromNotification), name: .NSCalendarDayChanged, object: nil
        )
        Task { await requestAccess() }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    var hasFullAccess: Bool {
        authorizationStatus == .fullAccess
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

    private func reload() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        guard hasFullAccess else {
            events = []
            return
        }

        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        guard let endOfTomorrow = calendar.date(byAdding: .day, value: 2, to: startOfToday) else { return }
        let hiddenCalendarIDs = Set(UserDefaults.standard.stringArray(forKey: Self.hiddenCalendarIDsKey) ?? [])
        let predicate = eventStore.predicateForEvents(withStart: startOfToday, end: endOfTomorrow, calendars: nil)
        events = eventStore.events(matching: predicate)
            .filter {
                CalendarEventFilter.includes(
                    startDate: $0.startDate,
                    endDate: $0.endDate,
                    calendarIdentifier: $0.calendar.calendarIdentifier,
                    now: now,
                    hiddenCalendarIdentifiers: hiddenCalendarIDs,
                    calendar: calendar
                )
            }
            .sorted { $0.startDate < $1.startDate }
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
