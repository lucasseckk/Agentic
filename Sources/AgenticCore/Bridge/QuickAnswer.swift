import Foundation

/// The answers available from the global shortcuts, applied to the oldest request.
public enum QuickAnswer: String, CaseIterable, Sendable {
    case yes
    case no
    case always

    /// The decision this shortcut means for `request`, or nil if it does not apply.
    /// For a choice question "yes" picks the first option and "always" does nothing; "always"
    /// also does nothing without a checked rule to store (#78).
    public func decision(for request: PermissionRequest) -> PermissionDecision? {
        switch (self, request.isQuestion) {
        case (.yes, false): .allow
        case (.yes, true): .choose(0)
        case (.no, _): .deny
        case (.always, false): request.alwaysAllowScope == nil ? nil : .allowAlways
        case (.always, true): nil
        }
    }
}

extension PermissionRequest {
    /// The request offers options to choose from instead of asking for permission.
    public var isQuestion: Bool { !options.isEmpty }

    /// The session's name, e.g. "Agentic · main".
    public var projectName: String { session.displayName }

    /// Seconds left until the bridge gives up, never negative.
    public func remainingTime(timeout: TimeInterval, now: Date = .now) -> TimeInterval {
        max(0, timeout - now.timeIntervalSince(date))
    }
}
