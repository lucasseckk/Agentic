import Foundation
import Testing
@testable import AgenticCore

struct QuickAnswerTests {
    let session = SessionInfo(agent: "claude", sessionID: "s", cwd: "/Users/me/Developer/Agentic")

    var permission: PermissionRequest { PermissionRequest(session: session, title: "Bash", detail: "ls") }
    var question: PermissionRequest { PermissionRequest(session: session, title: "Frage", options: ["A", "B"]) }

    @Test func permissionAnswers() {
        #expect(QuickAnswer.yes.decision(for: permission) == .allow)
        #expect(QuickAnswer.no.decision(for: permission) == .deny)
        #expect(QuickAnswer.always.decision(for: permission) == nil)
    }

    @Test func alwaysNeedsACheckedRule() {
        var scoped = permission
        scoped.alwaysAllowScope = "Bash(ls) · nur diese Sitzung"
        #expect(QuickAnswer.always.decision(for: scoped) == .allowAlways)
    }

    @Test func questionAnswers() {
        #expect(QuickAnswer.yes.decision(for: question) == .choose(0))
        #expect(QuickAnswer.no.decision(for: question) == .deny)
        #expect(QuickAnswer.always.decision(for: question) == nil)
    }

    @Test func projectNameFromWorkingDirectory() {
        #expect(permission.projectName == "Agentic")
        let rootSession = SessionInfo(agent: "codex", sessionID: "s", cwd: "/")
        #expect(PermissionRequest(session: rootSession, title: "x").projectName == "codex")
    }

    @Test func remainingTimeCountsDownToZero() {
        let start = Date(timeIntervalSince1970: 1000)
        let request = PermissionRequest(session: session, title: "Bash", date: start)
        #expect(request.remainingTime(timeout: 180, now: start.addingTimeInterval(30)) == 150)
        #expect(request.remainingTime(timeout: 180, now: start.addingTimeInterval(500)) == 0)
    }
}
