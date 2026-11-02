import AgenticCore
import Foundation
import Testing

struct MergeNoticeTests {
    @Test func parsesMergedPullRequestsAndSkipsUnmerged() throws {
        let merges = try MergeNotice.parse(fixture())
        #expect(merges.map(\.title) == ["Anfragen als kleines Menü", "Signatur-Fix"])
        #expect(merges[0].repository == "lucasseckk/Agentic")
        #expect(merges[0].url.absoluteString == "https://github.com/lucasseckk/Agentic/pull/60")
    }

    @Test func announcesOnlyMergesAfterStartOldestFirst() throws {
        let merges = try MergeNotice.parse(fixture())
        let start = try #require(ISO8601DateFormatter().date(from: "2026-11-02T01:00:00Z"))
        #expect(MergeNotice.new(in: merges, since: start, announced: []).map(\.title) == ["Signatur-Fix", "Anfragen als kleines Menü"])
        let late = try #require(ISO8601DateFormatter().date(from: "2026-11-02T01:38:00Z"))
        #expect(MergeNotice.new(in: merges, since: late, announced: []).map(\.title) == ["Anfragen als kleines Menü"])
    }

    @Test func doesNotAnnounceTwice() throws {
        let merges = try MergeNotice.parse(fixture())
        let announced = Set(merges.map(\.id))
        #expect(MergeNotice.new(in: merges, since: .distantPast, announced: announced).isEmpty)
    }

    private func fixture() throws -> Data {
        let url = try #require(Bundle.module.url(forResource: "github-merged", withExtension: "json"))
        return try Data(contentsOf: url)
    }
}
