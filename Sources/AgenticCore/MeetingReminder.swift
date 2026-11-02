import Foundation

/// When a calendar event shows up below the notch (#76).
public enum MeetingReminderLead: String, CaseIterable, Sendable {
    case off
    case atStart
    case oneMinute
    case fiveMinutes

    public static let defaultsKey = "meeting.reminder"
    public static let standard = MeetingReminderLead.atStart

    /// How long before the start the notice appears; nil when off.
    public var lead: TimeInterval? {
        switch self {
        case .off: nil
        case .atStart: 0
        case .oneMinute: 60
        case .fiveMinutes: 300
        }
    }

    public var title: String {
        switch self {
        case .off: "Aus"
        case .atStart: "Bei Beginn"
        case .oneMinute: "1 Minute vorher"
        case .fiveMinutes: "5 Minuten vorher"
        }
    }
}

public enum MeetingReminder {
    /// The notice stays this long, without animation.
    public static let shownFor: TimeInterval = 60

    /// An event the reminder looks at.
    public struct Candidate: Equatable, Sendable {
        public let id: String
        public let startDate: Date
        public let isAllDay: Bool

        public init(id: String, startDate: Date, isAllDay: Bool) {
            self.id = id
            self.startDate = startDate
            self.isAllDay = isAllDay
        }
    }

    /// Events whose reminder is due now: from `lead` before the start for one minute, so a
    /// reminder missed while the Mac slept does not pop up long after. All-day events and
    /// announced ones are skipped.
    public static func due(_ candidates: [Candidate], now: Date, lead: TimeInterval, announced: Set<String>) -> [Candidate] {
        candidates
            .filter { candidate in
                let remindAt = candidate.startDate.addingTimeInterval(-lead)
                return !candidate.isAllDay && !announced.contains(candidate.id)
                    && now >= remindAt && now < remindAt.addingTimeInterval(shownFor)
            }
            .sorted { $0.startDate < $1.startDate }
    }
}

/// Finds the link to join an online meeting in an event's URL, location or notes.
public enum MeetingLink {
    /// Hosts of the common meeting services, matched as suffix.
    static let hosts = [
        "teams.microsoft.com", "teams.live.com", "zoom.us", "meet.google.com", "webex.com",
        "whereby.com", "facetime.apple.com", "gotomeeting.com", "chime.aws",
    ]

    public static func find(in texts: [String?]) -> URL? {
        let urlPattern = /https:\/\/[^\s<>"')\]]+/
        for text in texts.compactMap(\.self) {
            for match in text.matches(of: urlPattern) {
                // A link at the end of a sentence must not take the full stop with it.
                let link = String(match.output).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?"))
                guard let url = URL(string: link), let host = url.host()?.lowercased() else { continue }
                if hosts.contains(where: { host == $0 || host.hasSuffix("." + $0) }) {
                    return url
                }
            }
        }
        return nil
    }
}
