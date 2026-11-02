import Foundation

/// What a session is doing right now.
public enum SessionStatus: Equatable, Sendable {
    /// Waiting for the user's next prompt (started or finished a turn).
    case idle
    case working
    /// A request waits for an answer in the island.
    case waiting
    /// A request ran out of time; the agent stopped and waits in the terminal.
    case timedOut
}

/// One agent session as the island shows it.
public struct SessionState: Equatable, Identifiable, Sendable {
    public var info: SessionInfo
    public var status: SessionStatus
    /// The latest tool or action, e.g. "Bash".
    public var lastAction: String?
    public var startedAt: Date
    public var updatedAt: Date
    /// Waiting requests of this session.
    public var pendingRequests = 0

    public var id: String { info.sessionID }
}

/// The colour of the status pill: the most urgent state of all sessions.
public enum IslandStatus: Int, Comparable, Sendable {
    case idle, working, waiting, timedOut

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// Folds bridge events and request changes into per-session state. A value type
/// so the rules are testable without sockets or UI.
public struct SessionTracker: Equatable, Sendable {
    /// A withdrawn request counts as timed out if it waited at least this close to the
    /// timeout; earlier withdrawals mean the user answered in the terminal.
    static let timeoutTolerance: TimeInterval = 3

    public private(set) var sessions: [String: SessionState] = [:]
    /// Timeouts the user has not seen yet; they keep the pill red.
    public private(set) var unseenTimeouts: Set<String> = []

    public init() {}

    public mutating func apply(_ event: SessionEvent) {
        let id = event.session.sessionID
        if event.kind == .ended {
            sessions[id] = nil
            unseenTimeouts.remove(id)
            return
        }
        var session = sessions[id] ?? SessionState(info: event.session, status: .idle, startedAt: event.date, updatedAt: event.date)
        // Events without a label (e.g. "stopped") keep the name found earlier.
        let label = event.session.label ?? session.info.label
        session.info = event.session
        session.info.label = label
        session.updatedAt = event.date
        // Any activity means the user continued in the terminal.
        unseenTimeouts.remove(id)
        switch event.kind {
        case .started, .stopped:
            session.status = session.pendingRequests > 0 ? .waiting : .idle
        case .promptSubmitted:
            session.status = .working
        case .toolStarted:
            session.status = session.pendingRequests > 0 ? .waiting : .working
            session.lastAction = event.detail ?? session.lastAction
        case .ended:
            break
        }
        sessions[id] = session
    }

    public mutating func requestOpened(_ request: PermissionRequest) {
        let id = request.session.sessionID
        var session = sessions[id] ?? SessionState(info: request.session, status: .idle, startedAt: request.date, updatedAt: request.date)
        session.pendingRequests += 1
        session.status = .waiting
        session.lastAction = request.detail ?? request.title
        session.updatedAt = request.date
        unseenTimeouts.remove(id)
        sessions[id] = session
    }

    public mutating func requestAnswered(_ request: PermissionRequest, now: Date = .now) {
        closeRequest(request, now: now) { $0 > 0 ? .waiting : .working }
    }

    /// The bridge hung up before an answer: a timeout, or the user answered in the terminal.
    public mutating func requestWithdrawn(_ request: PermissionRequest, timeout: TimeInterval, now: Date = .now) {
        let timedOut = now.timeIntervalSince(request.date) >= timeout - Self.timeoutTolerance
        closeRequest(request, now: now) { remaining in
            if remaining > 0 { return .waiting }
            return timedOut ? .timedOut : .working
        }
        if timedOut {
            unseenTimeouts.insert(request.session.sessionID)
        }
    }

    /// Opening the island counts as having seen the timeouts.
    public mutating func acknowledgeTimeouts() {
        unseenTimeouts.removeAll()
    }

    /// Ends sessions without activity for `maxAge`, e.g. after a crash without SessionEnd.
    public mutating func removeStale(olderThan maxAge: TimeInterval, now: Date = .now) {
        sessions = sessions.filter { now.timeIntervalSince($0.value.updatedAt) < maxAge || $0.value.pendingRequests > 0 }
        unseenTimeouts.formIntersection(sessions.keys)
    }

    public var islandStatus: IslandStatus {
        if !unseenTimeouts.isEmpty { return .timedOut }
        let statuses = sessions.values.map(\.status)
        if statuses.contains(.waiting) { return .waiting }
        if statuses.contains(.working) { return .working }
        return .idle
    }

    /// Sessions of one agent, the ones that need attention first, then the newest.
    public func sessions(forAgent agent: String) -> [SessionState] {
        sessions { $0 == agent }
    }

    /// Sessions of the agents `includesAgent` accepts, sorted like `sessions(forAgent:)`.
    public func sessions(where includesAgent: (String) -> Bool) -> [SessionState] {
        sessions.values
            .filter { includesAgent($0.info.agent) }
            .sorted { lhs, rhs in
                let order: (SessionStatus) -> Int = { [.waiting: 0, .timedOut: 1, .working: 2, .idle: 3][$0]! }
                return (order(lhs.status), rhs.updatedAt) < (order(rhs.status), lhs.updatedAt)
            }
    }

    private mutating func closeRequest(_ request: PermissionRequest, now: Date, status: (Int) -> SessionStatus) {
        let id = request.session.sessionID
        guard var session = sessions[id] else { return }
        session.pendingRequests = max(0, session.pendingRequests - 1)
        session.status = status(session.pendingRequests)
        session.updatedAt = now
        sessions[id] = session
    }
}
