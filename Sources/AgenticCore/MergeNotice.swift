import Foundation

/// A pull request that was merged, announced briefly below the notch (#54).
public struct MergeNotice: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let repository: String
    public let mergedAt: Date
    public let url: URL

    public init(title: String, repository: String, mergedAt: Date, url: URL) {
        id = url.absoluteString
        self.title = title
        self.repository = repository
        self.mergedAt = mergedAt
        self.url = url
    }

    /// The search query for recently merged pull requests the user is involved in.
    public static let searchQuery = "is:pr is:merged involves:@me"

    /// Parses a search response; entries without a merge date are skipped.
    public static func parse(_ data: Data) throws -> [MergeNotice] {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(SearchPayload.self, from: data).items.compactMap { item in
            guard let mergedAt = item.pullRequest?.mergedAt, let url = item.htmlUrl else { return nil }
            let parts = item.repositoryUrl?.pathComponents.suffix(2) ?? []
            return MergeNotice(title: item.title, repository: parts.joined(separator: "/"), mergedAt: mergedAt, url: url)
        }
    }

    /// Merges to announce: after `since` (the app start, so old merges stay quiet) and not
    /// announced before, oldest first.
    public static func new(in merges: [MergeNotice], since: Date, announced: Set<String>) -> [MergeNotice] {
        merges
            .filter { $0.mergedAt > since && !announced.contains($0.id) }
            .sorted { $0.mergedAt < $1.mergedAt }
    }
}

private struct SearchPayload: Decodable {
    let items: [Item]

    struct Item: Decodable {
        let title: String
        let htmlUrl: URL?
        let repositoryUrl: URL?
        let pullRequest: PullRequest?
    }

    struct PullRequest: Decodable {
        let mergedAt: Date?
    }
}
