import Foundation

/// How impatient the agent's figure is while a request waits. The timeout is split into
/// thirds; in the last seconds before it the figure walks away.
public enum EscalationStage: Int, CaseIterable, Comparable, Sendable {
    /// First third: jumps happily to get attention.
    case happy
    /// Second third: taps its foot.
    case impatient
    /// Last third: stomps angrily.
    case angry
    /// Just before the timeout: turns around and leaves.
    case leaving

    /// Seconds before the timeout in which the figure walks away.
    public static let leavingDuration: TimeInterval = 3

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    public init(elapsed: TimeInterval, timeout: TimeInterval) {
        let third = timeout / 3
        switch elapsed {
        case ..<third: self = .happy
        case ..<(2 * third): self = .impatient
        case ..<(timeout - Self.leavingDuration): self = .angry
        default: self = .leaving
        }
    }

    /// Progress of the walk-away, 0 when it starts and 1 at the timeout.
    public static func leavingProgress(elapsed: TimeInterval, timeout: TimeInterval) -> Double {
        let start = timeout - leavingDuration
        return min(1, max(0, (elapsed - start) / leavingDuration))
    }
}

/// Settings shared by the app and the bridge CLI through the app's defaults domain.
public enum AgenticDefaults {
    public static let suiteName = "io.github.lucasseckk.Agentic"
    public static let requestTimeoutKey = "requestTimeout"
    public static let defaultRequestTimeout: TimeInterval = 180
    /// Settable range for the timeout; agents' hook timeouts cover the upper bound.
    public static let requestTimeoutRange: ClosedRange<TimeInterval> = 30...600

    /// The app's domain. Inside Agentic.app (the app and the bridge next to it) that is
    /// the standard domain; macOS rejects the own bundle ID as suite name.
    public static var store: UserDefaults {
        Bundle.main.bundleIdentifier == suiteName ? .standard : UserDefaults(suiteName: suiteName) ?? .standard
    }

    /// Seconds a request waits for an answer before it is aborted like ESC.
    public static var requestTimeout: TimeInterval {
        let value = store.double(forKey: requestTimeoutKey)
        return value > 0 ? min(max(value, requestTimeoutRange.lowerBound), requestTimeoutRange.upperBound) : defaultRequestTimeout
    }
}
