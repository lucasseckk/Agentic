import Foundation
import Testing
@testable import AgenticCore

struct CustomAgentTests {
    @Test func roundTripsThroughDefaults() {
        let agents = [CustomAgent(id: "deploy-bot", name: "Deploy", color: "#4A90E2")]
        #expect(CustomAgent.decode(CustomAgent.encode(agents)) == agents)
        #expect(CustomAgent.decode(nil).isEmpty)
        #expect(CustomAgent.decode(Data("kaputt".utf8)).isEmpty)
    }

    @Test func validatesIDs() {
        let existing = [CustomAgent(id: "deploy-bot", name: "Deploy", color: "#4A90E2")]
        #expect(CustomAgent.problem(withID: "my_agent-2", existing: existing) == nil)
        #expect(CustomAgent.problem(withID: "", existing: existing) != nil)
        #expect(CustomAgent.problem(withID: "Mein Agent", existing: existing) != nil)
        #expect(CustomAgent.problem(withID: "codex", existing: existing) != nil)
        #expect(CustomAgent.problem(withID: "deploy-bot", existing: existing) != nil)
    }

    @Test func parsesAndFormatsColours() throws {
        let rgb = try #require(CustomAgent(id: "a", name: "A", color: "#FF8000").rgb)
        #expect(rgb.red == 1 && rgb.blue == 0)
        #expect(abs(rgb.green - 128.0 / 255) < 0.001)
        #expect(CustomAgent(id: "a", name: "A", color: "rot").rgb == nil)
        #expect(CustomAgent.hex(red: 1, green: 128.0 / 255, blue: 0) == "#FF8000")
    }

    @Test func filtersSessionsByAgentPredicate() {
        var tracker = SessionTracker()
        for agent in ["claude", "bot", "other"] {
            tracker.apply(SessionEvent(session: SessionInfo(agent: agent, sessionID: agent, cwd: "/tmp"), kind: .started))
        }
        let unassigned = tracker.sessions { $0 != "claude" }
        #expect(Set(unassigned.map(\.info.agent)) == ["bot", "other"])
    }
}
