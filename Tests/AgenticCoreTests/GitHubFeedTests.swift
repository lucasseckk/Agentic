import Foundation
import Testing
@testable import AgenticCore

struct GitHubFeedTests {
    @Test func parsesNotificationsAndConvertsBrowserURLs() throws {
        let items = try GitHubFeed.parseNotifications(fixture("github-notifications"))

        #expect(items.count == 2)
        #expect(items[0].kind == .pullRequest)
        #expect(items[0].repository == "lucasseckk/Agentic")
        #expect(items[0].url.absoluteString == "https://github.com/lucasseckk/Agentic/pull/37")
        #expect(items[1].kind == .mention)
        #expect(items.allSatisfy { $0.isUnread })
    }

    @Test func parsesSearchResultsWithoutNetwork() throws {
        let items = try GitHubFeed.parseSearchResults(fixture("github-search"))

        #expect(items.map(\.kind) == [.issue, .pullRequest])
        #expect(items.map(\.repository) == ["lucasseckk/Agentic", "lucasseckk/Agentic"])
        #expect(items.allSatisfy { !$0.isUnread })
    }

    @Test func mergesDuplicatesUsingLatestDataAndUnreadState() throws {
        let notifications = try GitHubFeed.parseNotifications(fixture("github-notifications"))
        let search = try GitHubFeed.parseSearchResults(fixture("github-search"))

        let items = GitHubFeed.merged([notifications, search])

        #expect(items.count == 3)
        #expect(items.map(\.title) == ["Calendar styling updated", "Improve the GitHub tab", "Add shelf tab"])
        #expect(items[0].kind == .mention)
        #expect(items[0].isUnread)
    }

    @Test func limitsFeedToTwentyNewestItems() {
        let items = (0..<25).map { index in
            GitHubFeedItem(
                id: "\(index)",
                kind: .issue,
                title: "Issue \(index)",
                repository: "owner/repo",
                updatedAt: Date(timeIntervalSince1970: Double(index)),
                url: URL(string: "https://github.com/owner/repo/issues/\(index)")!,
                isUnread: false
            )
        }

        let result = GitHubFeed.merged([items])

        #expect(result.count == 20)
        #expect(result.first?.title == "Issue 24")
        #expect(result.last?.title == "Issue 5")
    }

    private func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "json"))
        return try Data(contentsOf: url)
    }
}
