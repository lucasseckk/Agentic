import AgenticCore
import Foundation
import Observation
import Synchronization

/// Loads the GitHub entries visible to the authenticated gh user. Refreshes in the
/// background every five minutes, so the tab counter stays current while the tab is closed.
@MainActor
@Observable
final class GitHubService {
    private(set) var items: [GitHubFeedItem] = []
    private(set) var isLoading = false
    private(set) var message: String?

    var unreadCount: Int { items.count(where: \.isUnread) }
    /// New pull requests waiting below the notch for the user, oldest first (#71).
    private(set) var pendingPullRequests: [PullRequestNotice] = []
    @ObservationIgnored private var announcedPullRequests: Set<String> = []
    /// Pull requests opened before the app started stay quiet. `AGENTIC_PRS_SINCE=<ISO 8601>`
    /// moves that point back, e.g. to check the notice.
    @ObservationIgnored private let startDate = ProcessInfo.processInfo.environment["AGENTIC_PRS_SINCE"]
        .flatMap { try? Date($0, strategy: .iso8601) } ?? .now

    /// Opening the tab refreshes at most this often; the search API allows 30 requests a
    /// minute and each refresh makes four.
    private static let minimumInterval: TimeInterval = 60
    @ObservationIgnored private var lastRefresh: Date?

    init() {
        Task { [weak self] in await self?.refreshPeriodically() }
        Task { [weak self] in await self?.watchPullRequests() }
    }

    /// Removes a pull request from the notch, after it was opened, merged or dismissed.
    func dismiss(_ pullRequest: PullRequestNotice) {
        pendingPullRequests.removeAll { $0.id == pullRequest.id }
    }

    /// Squash-merges the pull request and deletes its branch, as done by hand so far.
    func merge(_ pullRequest: PullRequestNotice) async throws {
        try await GitHubClient().merge(pullRequest)
        Task { await refresh() }
    }

    /// Looks for new pull requests every minute. One search request a minute stays well
    /// below the limit next to the feed refresh.
    private func watchPullRequests() async {
        while !Task.isCancelled {
            if let pullRequests = try? await GitHubClient().fetchOpenPullRequests() {
                let new = PullRequestNotice.new(in: pullRequests, since: startDate, announced: announcedPullRequests)
                announcedPullRequests.formUnion(new.map(\.id))
                pendingPullRequests.append(contentsOf: new)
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
        } catch GitHubClientError.cliMissing {
            items = []
            message = "GitHub CLI nicht gefunden. Installiere sie mit „brew install gh“ und melde dich mit „gh auth login“ an."
        } catch {
            // Keep what was loaded before; the message only replaces an empty list (#99).
            if items.isEmpty { message = "GitHub konnte nicht geladen werden." }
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
    /// `gh auth token` once per app run instead of on every refresh; cleared when GitHub
    /// rejects it (#99).
    private static let cachedToken = Mutex<String?>(nil)

    /// Builds the feed from every source that answered; one failed search (e.g. the search
    /// limit) no longer drops the whole feed (#99).
    func fetchFeed() async throws -> [GitHubFeedItem] {
        let token = try await authToken()
        async let notifications = section { try GitHubFeed.parseNotifications(await request(path: "/notifications", token: token)) }
        async let reviews = section {
            try GitHubFeed.parseSearchResults(await search("is:open review-requested:@me", token: token), kindOverride: .pullRequest)
        }
        async let assigned = section { try GitHubFeed.parseSearchResults(await search("is:open assignee:@me", token: token)) }
        async let mentions = section {
            try GitHubFeed.parseSearchResults(await search("is:open mentions:@me", token: token), kindOverride: .mention)
        }
        async let authored = section { try GitHubFeed.parseSearchResults(await search("is:open author:@me", token: token)) }

        let sections = await [notifications, reviews, assigned, mentions, authored]
        let loaded = sections.compactMap { try? $0.get() }
        guard !loaded.isEmpty else { _ = try sections[0].get(); return [] }
        return GitHubFeed.merged(loaded)
    }

    private func section(_ load: @Sendable () async throws -> [GitHubFeedItem]) async -> Result<[GitHubFeedItem], Error> {
        do {
            return .success(try await load())
        } catch {
            return .failure(error)
        }
    }

    func fetchOpenPullRequests() async throws -> [PullRequestNotice] {
        try await PullRequestNotice.parse(search(PullRequestNotice.searchQuery, token: authToken()))
    }

    func merge(_ pullRequest: PullRequestNotice) async throws {
        let token = try await authToken()
        let detailsData = try await request(path: pullRequest.apiPath, queryItems: [], token: token)
        let details = try JSONDecoder().decode(PullRequestDetails.self, from: detailsData)
        guard details.mergeable != false else { throw GitHubClientError.notMergeable }
        _ = try await request(
            path: pullRequest.mergePath, queryItems: [], token: token,
            method: "PUT", body: ["merge_method": "squash", "sha": details.head.sha]
        )
        // Only branches in the same repository are deleted, never a fork's.
        if details.head.repo?.fullName == pullRequest.repository {
            _ = try? await request(
                path: "/repos/\(pullRequest.repository)/git/refs/heads/\(details.head.ref)", queryItems: [], token: token,
                method: "DELETE"
            )
        }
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
        token: String,
        method: String = "GET",
        body: [String: String]? = nil
    ) async throws -> Data {
        var components = URLComponents(string: "https://api.github.com\(path)")
        components?.queryItems = queryItems.isEmpty ? nil : queryItems
        guard let url = components?.url else { throw GitHubClientError.invalidResponse }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.httpMethod = method
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2026-03-10", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("Agentic", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw GitHubClientError.invalidResponse }
        if response.statusCode == 401 {
            Self.cachedToken.withLock { $0 = nil }
            throw GitHubClientError.notAuthenticated
        }
        guard 200..<300 ~= response.statusCode else { throw GitHubClientError.invalidResponse }
        return data
    }

    private func authToken() async throws -> String {
        if let token = Self.cachedToken.withLock({ $0 }) { return token }
        let token = try await Self.tokenFromGH()
        Self.cachedToken.withLock { $0 = token }
        return token
    }

    /// Asks `gh` for the token, giving up after ten seconds (e.g. a locked keychain) so a
    /// hanging `gh` cannot stop every later refresh (#99).
    private static func tokenFromGH() async throws -> String {
        try await Task.detached(priority: .utility) {
            guard let gh = GitHubCLI.path() else { throw GitHubClientError.cliMissing }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: gh)
            process.arguments = ["auth", "token"]
            let output = Pipe()
            process.standardOutput = output
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
            } catch {
                throw GitHubClientError.notAuthenticated
            }
            let deadline = Date.now.addingTimeInterval(10)
            while process.isRunning, Date.now < deadline {
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard !process.isRunning else {
                process.terminate()
                throw GitHubClientError.invalidResponse
            }
            guard process.terminationStatus == 0 else { throw GitHubClientError.notAuthenticated }
            let token = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !token.isEmpty else { throw GitHubClientError.notAuthenticated }
            return token
        }.value
    }
}

private enum GitHubClientError: LocalizedError {
    case notAuthenticated
    case cliMissing
    case invalidResponse
    case notMergeable

    var errorDescription: String? {
        switch self {
        case .notAuthenticated: "Nicht bei GitHub angemeldet (gh auth login)."
        case .cliMissing: "GitHub CLI nicht gefunden (brew install gh)."
        case .invalidResponse: "GitHub hat den Merge abgelehnt."
        case .notMergeable: "Nicht mergebar, z. B. wegen Konflikten."
        }
    }
}

/// The fields of a pull request needed to merge it safely.
private struct PullRequestDetails: Decodable {
    let mergeable: Bool?
    let head: Head

    struct Head: Decodable {
        let ref: String
        let sha: String
        let repo: Repository?
    }

    struct Repository: Decodable {
        let fullName: String

        enum CodingKeys: String, CodingKey {
            case fullName = "full_name"
        }
    }
}
