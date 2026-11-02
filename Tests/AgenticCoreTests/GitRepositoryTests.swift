import Foundation
import Testing
@testable import AgenticCore

struct GitRepositoryTests {
    private func makeTemp() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "agentic-git-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url.resolvingSymlinksInPath()
    }

    private func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    @Test func namesRepositoryAndBranchFromSubdirectory() throws {
        let root = try makeTemp()
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = root.appending(path: "Agentic")
        try write("ref: refs/heads/claude/35-session-names\n", to: repo.appending(path: ".git/HEAD"))
        let sub = repo.appending(path: "Sources/Core")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        #expect(GitRepository.label(forDirectory: sub.path) == "Agentic · claude/35-session-names")
    }

    @Test func namesWorktreeAfterMainRepository() throws {
        let root = try makeTemp()
        defer { try? FileManager.default.removeItem(at: root) }
        let mainGit = root.appending(path: "Agentic/.git")
        try write("ref: refs/heads/main\n", to: mainGit.appending(path: "HEAD"))
        let worktreeGit = mainGit.appending(path: "worktrees/claude-35")
        try write("ref: refs/heads/claude/35-session-names\n", to: worktreeGit.appending(path: "HEAD"))
        try write("../..\n", to: worktreeGit.appending(path: "commondir"))
        let worktree = root.appending(path: "worktrees/claude-35")
        try write("gitdir: \(worktreeGit.path)\n", to: worktree.appending(path: ".git"))
        #expect(GitRepository.label(forDirectory: worktree.path) == "Agentic · claude/35-session-names")
    }

    @Test func showsShortCommitWhenDetached() throws {
        let root = try makeTemp()
        defer { try? FileManager.default.removeItem(at: root) }
        try write("e599908f3c2a1b\n", to: root.appending(path: "Tool/.git/HEAD"))
        #expect(GitRepository.label(forDirectory: root.appending(path: "Tool").path) == "Tool · e599908")
    }

    @Test func returnsNilOutsideRepositories() throws {
        let root = try makeTemp()
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(GitRepository.label(forDirectory: root.path) == nil)
        #expect(GitRepository.label(forDirectory: "") == nil)
    }
}

struct SessionLabelTests {
    @Test func displayNamePrefersLabelThenFolder() {
        #expect(SessionInfo(agent: "claude", sessionID: "s", cwd: "/x/Documents", label: "Agentic · main").displayName == "Agentic · main")
        #expect(SessionInfo(agent: "claude", sessionID: "s", cwd: "/x/Documents").displayName == "Documents")
        #expect(SessionInfo(agent: "claude", sessionID: "s", cwd: "/").displayName == "claude")
    }

    @Test func olderMessagesWithoutLabelStillDecode() throws {
        let json = #"{"agent":"codex","sessionID":"s","cwd":"/tmp/demo"}"#
        let info = try JSONDecoder().decode(SessionInfo.self, from: Data(json.utf8))
        #expect(info.label == nil)
        #expect(info.displayName == "demo")
    }
}

struct ToolDirectoryTests {
    @Test func findsDirectoryOfTouchedFile() {
        #expect(AgentHook.workingDirectory(of: ["file_path": "/Users/me/Developer/Agentic/README.md"], cwd: "/Users/me/Documents") == "/Users/me/Developer/Agentic")
        #expect(AgentHook.workingDirectory(of: ["file_path": "notes/a.md"], cwd: "/tmp/x") == "/tmp/x/notes")
    }

    @Test func findsTargetOfCdInCommand() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        #expect(AgentHook.workingDirectory(of: ["command": "cd ~/Developer/Agentic && swift build"], cwd: "/tmp") == "\(home)/Developer/Agentic")
        #expect(AgentHook.workingDirectory(of: ["command": "git status; cd \"/opt/repo\" && ls"], cwd: "/tmp") == "/opt/repo")
        #expect(AgentHook.workingDirectory(of: ["command": "ls -la"], cwd: "/tmp") == nil)
    }

    @Test func trackerKeepsLabelWhenLaterEventsHaveNone() {
        var tracker = SessionTracker()
        tracker.apply(SessionEvent(session: SessionInfo(agent: "claude", sessionID: "s", cwd: "/x/Documents", label: "Agentic · main"), kind: .toolStarted))
        tracker.apply(SessionEvent(session: SessionInfo(agent: "claude", sessionID: "s", cwd: "/x/Documents"), kind: .stopped))
        #expect(tracker.sessions["s"]?.info.displayName == "Agentic · main")
    }
}
