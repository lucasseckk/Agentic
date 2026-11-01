import Foundation
import Testing
@testable import AgenticCore

struct SessionTrackerTests {
    let start = Date(timeIntervalSince1970: 10_000)
    let agentic = SessionInfo(agent: "claude", sessionID: "a", cwd: "/Developer/Agentic")
    let portfolio = SessionInfo(agent: "claude", sessionID: "b", cwd: "/Developer/portfolio")

    func event(_ kind: SessionEvent.Kind, _ session: SessionInfo, detail: String? = nil, at seconds: TimeInterval = 0) -> SessionEvent {
        SessionEvent(session: session, kind: kind, detail: detail, date: start.addingTimeInterval(seconds))
    }

    func request(_ session: SessionInfo, at seconds: TimeInterval = 0) -> PermissionRequest {
        PermissionRequest(session: session, title: "Bash", detail: "ls", date: start.addingTimeInterval(seconds))
    }

    @Test func idleWithoutSessions() {
        #expect(SessionTracker().islandStatus == .idle)
    }

    @Test func sessionLifecycle() {
        var tracker = SessionTracker()
        tracker.apply(event(.started, agentic))
        #expect(tracker.sessions["a"]?.status == .idle)
        #expect(tracker.islandStatus == .idle)

        tracker.apply(event(.promptSubmitted, agentic, at: 1))
        tracker.apply(event(.toolStarted, agentic, detail: "Read", at: 2))
        #expect(tracker.sessions["a"]?.status == .working)
        #expect(tracker.sessions["a"]?.lastAction == "Read")
        #expect(tracker.islandStatus == .working)

        tracker.apply(event(.stopped, agentic, at: 3))
        #expect(tracker.islandStatus == .idle)

        tracker.apply(event(.ended, agentic, at: 4))
        #expect(tracker.sessions.isEmpty)
    }

    @Test func waitingBeatsWorking() {
        var tracker = SessionTracker()
        tracker.apply(event(.promptSubmitted, portfolio))
        let waiting = request(agentic)
        tracker.requestOpened(waiting)
        #expect(tracker.islandStatus == .waiting)

        tracker.requestAnswered(waiting, now: start.addingTimeInterval(5))
        #expect(tracker.sessions["a"]?.status == .working)
        #expect(tracker.islandStatus == .working)
    }

    @Test func timeoutStaysRedUntilSeen() {
        var tracker = SessionTracker()
        let late = request(agentic)
        tracker.requestOpened(late)
        tracker.requestWithdrawn(late, timeout: 180, now: start.addingTimeInterval(180))
        #expect(tracker.sessions["a"]?.status == .timedOut)
        #expect(tracker.islandStatus == .timedOut)

        tracker.acknowledgeTimeouts()
        #expect(tracker.islandStatus == .idle)
        #expect(tracker.sessions["a"]?.status == .timedOut, "the tab still shows the timeout")
    }

    @Test func activityInTerminalClearsTimeout() {
        var tracker = SessionTracker()
        let late = request(agentic)
        tracker.requestOpened(late)
        tracker.requestWithdrawn(late, timeout: 180, now: start.addingTimeInterval(181))
        tracker.apply(event(.promptSubmitted, agentic, at: 200))
        #expect(tracker.islandStatus == .working)
    }

    @Test func earlyWithdrawalIsNoTimeout() {
        var tracker = SessionTracker()
        let answeredInTerminal = request(agentic)
        tracker.requestOpened(answeredInTerminal)
        tracker.requestWithdrawn(answeredInTerminal, timeout: 180, now: start.addingTimeInterval(20))
        #expect(tracker.sessions["a"]?.status == .working)
        #expect(tracker.islandStatus == .working)
    }

    @Test func secondRequestKeepsSessionWaiting() {
        var tracker = SessionTracker()
        let first = request(agentic), second = request(agentic, at: 1)
        tracker.requestOpened(first)
        tracker.requestOpened(second)
        tracker.requestAnswered(first, now: start.addingTimeInterval(2))
        #expect(tracker.sessions["a"]?.status == .waiting)
        tracker.apply(event(.toolStarted, agentic, detail: "Bash", at: 3))
        #expect(tracker.sessions["a"]?.status == .waiting)
    }

    @Test func removesStaleSessions() {
        var tracker = SessionTracker()
        tracker.apply(event(.promptSubmitted, agentic))
        tracker.apply(event(.promptSubmitted, portfolio, at: 3000))
        tracker.removeStale(olderThan: 3600, now: start.addingTimeInterval(4000))
        #expect(Array(tracker.sessions.keys) == ["b"])
    }

    @Test func sessionsSortedByUrgencyThenRecency() {
        var tracker = SessionTracker()
        let codex = SessionInfo(agent: "codex", sessionID: "c", cwd: "/x")
        tracker.apply(event(.stopped, agentic, at: 10))
        tracker.apply(event(.promptSubmitted, portfolio, at: 5))
        tracker.apply(event(.promptSubmitted, codex))
        #expect(tracker.sessions(forAgent: "claude").map(\.id) == ["b", "a"])
        tracker.requestOpened(request(agentic, at: 20))
        #expect(tracker.sessions(forAgent: "claude").map(\.id) == ["a", "b"])
    }
}
