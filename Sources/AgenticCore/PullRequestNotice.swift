import Foundation

/// A new pull request to look at, shown below the notch like an agent request until the
/// user opens, merges or dismisses it (#71).
public struct PullRequestNotice: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    /// owner/name
    public let repository: String
    public let number: Int
    public let createdAt: Date
    public let url: URL

    public init(title: String, repository: String, number: Int, createdAt: Date, url: URL) {
        id = url.absoluteString
        self.title = title
        self.repository = repository
        self.number = number
        self.createdAt = createdAt
        self.url = url
    }

    /// Open pull requests the user is involved in: authored (also by agents working under
    /// the account), review requested, assigned or mentioned.
    public static let searchQuery = "is:pr is:open involves:@me"

    /// The REST path that merges this pull request.
    public var mergePath: String { "/repos/\(repository)/pulls/\(number)/merge" }
    public var apiPath: String { "/repos/\(repository)/pulls/\(number)" }

    /// Parses a search response.
    public static func parse(_ data: Data) throws -> [PullRequestNotice] {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(SearchPayload.self, from: data).items.compactMap { item in
            guard item.pullRequest != nil, let url = item.htmlUrl else { return nil }
            let parts = item.repositoryUrl?.pathComponents.suffix(2) ?? []
            return PullRequestNotice(
                title: item.title, repository: parts.joined(separator: "/"), number: item.number,
                createdAt: item.createdAt, url: url
            )
        }
    }

    /// Pull requests to announce: opened after `since` (the app start, so old ones stay
    /// quiet) and not announced before, oldest first.
    public static func new(in pullRequests: [PullRequestNotice], since: Date, announced: Set<String>) -> [PullRequestNotice] {
        pullRequests
            .filter { $0.createdAt > since && !announced.contains($0.id) }
            .sorted { $0.createdAt < $1.createdAt }
    }
}

private struct SearchPayload: Decodable {
    let items: [Item]

    struct Item: Decodable {
        let title: String
        let number: Int
        let createdAt: Date
        let htmlUrl: URL?
        let repositoryUrl: URL?
        let pullRequest: PullRequest?
    }

    struct PullRequest: Decodable {}
}
