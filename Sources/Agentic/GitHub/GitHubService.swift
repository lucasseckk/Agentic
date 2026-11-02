import AgenticCore
import Foundation
import Observation

/// Loads the GitHub entries visible to the authenticated gh user. Refreshes in the
/// background every five minutes, so the tab counter stays current while the tab is closed.
@MainActor
@Observable
final class GitHubService {
    private(set) var items: [GitHubFeedItem] = []
    private(set) var isLoading = false
    private(set) var message: String?

    var unreadCount: Int { items.count(where: \.isUnread) }
    /// Merges not yet shown below the notch, oldest first (#54).
    private(set) var pendingMerges: [MergeNotice] = []
    @ObservationIgnored private var announcedMerges: Set<String> = []
    /// Merges from before the app started stay quiet. `AGENTIC_MERGES_SINCE=<ISO 8601>`
    /// moves that point back, e.g. to check the notice.
    @ObservationIgnored private let startDate = ProcessInfo.processInfo.environment["AGENTIC_MERGES_SINCE"]
        .flatMap { try? Date($0, strategy: .iso8601) } ?? .now

    /// Opening the tab refreshes at most this often; the search API allows 30 requests a
    /// minute and each refresh makes four.
    private static let minimumInterval: TimeInterval = 60
    @ObservationIgnored private var lastRefresh: Date?

    init() {
        Task { [weak self] in await self?.refreshPeriodically() }
        Task { [weak self] in await self?.watchMerges() }
    }

    /// Removes the merge shown below the notch, after a few seconds or a click.
    func dismissMerge(_ merge: MergeNotice) {
        pendingMerges.removeAll { $0.id == merge.id }
    }

    /// Looks for new merges every minute, so the notice comes soon after the merge. One
    /// search request a minute stays well below the limit next to the feed refresh.
    private func watchMerges() async {
        while !Task.isCancelled {
            if let merges = try? await GitHubClient().fetchMerges() {
                let new = MergeNotice.new(in: merges, since: startDate, announced: announcedMerges)
                announcedMerges.formUnion(new.map(\.id))
                pendingMerges.append(contentsOf: new)
            }
            do {
                try await Task.sleep(for: .seconds(60))
            } catch {
                return
            }
        }
    }

    /// Refreshes unless the last refresh was less than a minute ago.
    func refreshIfStale() async {
        if let lastRefresh, Date.now.timeIntervalSince(lastRefresh) < Self.minimumInterval { return }
        await refresh()
    }

    func refresh() async {
        guard !isLoading else { return }
        lastRefresh = .now
        isLoading = true
        defer { isLoading = false }
        do {
            items = try await GitHubClient().fetchFeed()
            message = nil
        } catch GitHubClientError.notAuthenticated {
            items = []
            message = "Bitte melde dich mit „gh auth login“ bei GitHub an."
        } catch {
            message = "GitHub konnte nicht geladen werden."
        }
    }

    private func refreshPeriodically() async {
        await refresh()
        while !Task.isCancelled {
            do {
                try await Task.sleep(for: .seconds(300))
            } catch {
                return
            }
            await refresh()
        }
    }
}

private struct GitHubClient: Sendable {
    func fetchFeed() async throws -> [GitHubFeedItem] {
        let token = try await authToken()
        async let notifications = request(path: "/notifications", token: token)
        async let reviews = search("is:open review-requested:@me", token: token)
        async let assigned = search("is:open assignee:@me", token: token)
        async let mentions = search("is:open mentions:@me", token: token)
        async let authored = search("is:open author:@me", token: token)

        let payloads = try await (notifications, reviews, assigned, mentions, authored)
        return try GitHubFeed.merged([
            GitHubFeed.parseNotifications(payloads.0),
            GitHubFeed.parseSearchResults(payloads.1, kindOverride: .pullRequest),
            GitHubFeed.parseSearchResults(payloads.2),
            GitHubFeed.parseSearchResults(payloads.3, kindOverride: .mention),
            GitHubFeed.parseSearchResults(payloads.4),
        ])
    }

    func fetchMerges() async throws -> [MergeNotice] {
        try await MergeNotice.parse(search(MergeNotice.searchQuery, token: authToken()))
    }

    private func search(_ query: String, token: String) async throws -> Data {
        try await request(
            path: "/search/issues",
            queryItems: [
                URLQueryItem(name: "q", value: query),
                URLQueryItem(name: "sort", value: "updated"),
                URLQueryItem(name: "order", value: "desc"),
                URLQueryItem(name: "per_page", value: "20"),
            ],
            token: token
        )
    }

    private func request(
        path: String,
        queryItems: [URLQueryItem] = [URLQueryItem(name: "per_page", value: "50")],
        token: String
    ) async throws -> Data {
        var components = URLComponents(string: "https://api.github.com\(path)")
        components?.queryItems = queryItems
        guard let url = components?.url else { throw GitHubClientError.invalidResponse }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2026-03-10", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("Agentic", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse, 200..<300 ~= response.statusCode else {
            throw GitHubClientError.invalidResponse
        }
        return data
    }

    private func authToken() async throws -> String {
        try await Task.detached(priority: .utility) {
            let process = Process()
            let homebrewGH = "/opt/homebrew/bin/gh"
            if FileManager.default.isExecutableFile(atPath: homebrewGH) {
                process.executableURL = URL(fileURLWithPath: homebrewGH)
                process.arguments = ["auth", "token"]
            } else {
                process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
                process.arguments = ["gh", "auth", "token"]
            }
            let output = Pipe()
            process.standardOutput = output
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                throw GitHubClientError.notAuthenticated
            }
            guard process.terminationStatus == 0 else { throw GitHubClientError.notAuthenticated }
            let token = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !token.isEmpty else { throw GitHubClientError.notAuthenticated }
            return token
        }.value
    }
}

private enum GitHubClientError: Error {
    case notAuthenticated
    case invalidResponse
}
