import AgenticCore
import Foundation
import Testing

struct PullRequestNoticeTests {
    @Test func parsesPullRequestsAndSkipsIssues() throws {
        let pullRequests = try PullRequestNotice.parse(fixture())
        #expect(pullRequests.map(\.number) == [70, 12])
        #expect(pullRequests[0].repository == "lucasseckk/Agentic")
        #expect(pullRequests[0].mergePath == "/repos/lucasseckk/Agentic/pulls/70/merge")
        #expect(pullRequests[1].apiPath == "/repos/lucasseckk/Other/pulls/12")
    }

    @Test func announcesOnlyPullRequestsOpenedAfterStartOldestFirst() throws {
        let pullRequests = try PullRequestNotice.parse(fixture())
        let start = try #require(ISO8601DateFormatter().date(from: "2026-11-01T00:00:00Z"))
        #expect(PullRequestNotice.new(in: pullRequests, since: start, announced: []).map(\.number) == [70])
        #expect(PullRequestNotice.new(in: pullRequests, since: .distantPast, announced: []).map(\.number) == [12, 70])
    }

    @Test func doesNotAnnounceTwice() throws {
        let pullRequests = try PullRequestNotice.parse(fixture())
        let announced = Set(pullRequests.map(\.id))
        #expect(PullRequestNotice.new(in: pullRequests, since: .distantPast, announced: announced).isEmpty)
    }

    private func fixture() throws -> Data {
        let url = try #require(Bundle.module.url(forResource: "github-open-prs", withExtension: "json"))
        return try Data(contentsOf: url)
    }
}
