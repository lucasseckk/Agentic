import Foundation

/// One actionable entry in the GitHub tab.
public struct GitHubFeedItem: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case pullRequest
        case issue
        case mention
        case notification
    }

    public let id: String
    public let kind: Kind
    public let title: String
    public let repository: String
    public let updatedAt: Date
    public let url: URL
    public let isUnread: Bool

    public init(
        id: String,
        kind: Kind,
        title: String,
        repository: String,
        updatedAt: Date,
        url: URL,
        isUnread: Bool
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.repository = repository
        self.updatedAt = updatedAt
        self.url = url
        self.isUnread = isUnread
    }
}

/// Pure parsing and feed assembly for GitHub REST responses.
public enum GitHubFeed {
    public static func parseNotifications(_ data: Data) throws -> [GitHubFeedItem] {
        try decoder.decode([NotificationPayload].self, from: data).compactMap { payload in
            let subjectURL = payload.subject.url.flatMap(browserURL)
            guard let url = subjectURL ?? payload.repository.htmlUrl else { return nil }
            return GitHubFeedItem(
                id: subjectURL?.absoluteString ?? "notification:\(payload.id)",
                kind: notificationKind(type: payload.subject.type, reason: payload.reason),
                title: payload.subject.title,
                repository: payload.repository.fullName,
                updatedAt: payload.updatedAt,
                url: url,
                isUnread: payload.unread
            )
        }
    }

    public static func parseSearchResults(
        _ data: Data,
        kindOverride: GitHubFeedItem.Kind? = nil
    ) throws -> [GitHubFeedItem] {
        try decoder.decode(SearchPayload.self, from: data).items.compactMap { payload in
            guard let url = payload.htmlUrl else { return nil }
            return GitHubFeedItem(
                id: url.absoluteString,
                kind: kindOverride ?? (payload.pullRequest == nil ? .issue : .pullRequest),
                title: payload.title,
                repository: repositoryName(from: payload.repositoryUrl),
                updatedAt: payload.updatedAt,
                url: url,
                isUnread: false
            )
        }
    }

    public static func merged(_ groups: [[GitHubFeedItem]], limit: Int = 20) -> [GitHubFeedItem] {
        var itemsByID: [String: GitHubFeedItem] = [:]
        for item in groups.joined() {
            guard let existing = itemsByID[item.id] else {
                itemsByID[item.id] = item
                continue
            }
            let latest = item.updatedAt > existing.updatedAt ? item : existing
            itemsByID[item.id] = GitHubFeedItem(
                id: latest.id,
                kind: existing.kind == .mention || item.kind == .mention ? .mention : latest.kind,
                title: latest.title,
                repository: latest.repository,
                updatedAt: latest.updatedAt,
                url: latest.url,
                isUnread: existing.isUnread || item.isUnread
            )
        }
        return Array(itemsByID.values.sorted { $0.updatedAt > $1.updatedAt }.prefix(max(0, limit)))
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private static func notificationKind(type: String, reason: String) -> GitHubFeedItem.Kind {
        if reason == "mention" || reason == "team_mention" { return .mention }
        switch type {
        case "PullRequest": return .pullRequest
        case "Issue": return .issue
        default: return .notification
        }
    }

    private static func browserURL(from apiURL: URL) -> URL? {
        guard apiURL.host == "api.github.com" else { return apiURL }
        var components = apiURL.pathComponents.filter { $0 != "/" }
        guard components.count >= 4, components[0] == "repos" else { return nil }
        components.removeFirst()
        if components.count >= 3, components[2] == "pulls" {
            components[2] = "pull"
        }
        return URL(string: "https://github.com/\(components.joined(separator: "/"))")
    }

    private static func repositoryName(from apiURL: URL?) -> String {
        guard let components = apiURL?.pathComponents.filter({ $0 != "/" }), components.count >= 3 else { return "" }
        return "\(components[components.count - 2])/\(components[components.count - 1])"
    }
}

private struct NotificationPayload: Decodable {
    let id: String
    let unread: Bool
    let reason: String
    let updatedAt: Date
    let subject: Subject
    let repository: Repository

    struct Subject: Decodable {
        let title: String
        let type: String
        let url: URL?
    }

    struct Repository: Decodable {
        let fullName: String
        let htmlUrl: URL?
    }
}

private struct SearchPayload: Decodable {
    let items: [Item]

    struct Item: Decodable {
        let title: String
        let updatedAt: Date
        let htmlUrl: URL?
        let repositoryUrl: URL?
        let pullRequest: PullRequest?
    }

    struct PullRequest: Decodable {}
}
