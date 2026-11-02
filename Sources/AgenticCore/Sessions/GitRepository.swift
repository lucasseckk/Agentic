import Foundation

/// Names a working directory by its Git repository and branch, e.g. "Agentic · main".
/// Reads `.git` directly instead of starting `git`, because hooks call this on every event.
public enum GitRepository {
    /// "Repo · Branch" for a directory inside a Git checkout, nil outside of one.
    /// Worktrees are named after their main repository, not the worktree folder.
    public static func label(forDirectory path: String) -> String? {
        guard !path.isEmpty else { return nil }
        var directory = URL(filePath: path, directoryHint: .isDirectory).standardizedFileURL
        while true {
            if let gitDir = gitDirectory(in: directory) {
                let name = repositoryName(gitDir: gitDir, workTree: directory)
                return branch(gitDir: gitDir).map { "\(name) · \($0)" } ?? name
            }
            let parent = directory.deletingLastPathComponent()
            guard parent.path != directory.path else { return nil }
            directory = parent
        }
    }

    /// `.git` is a directory in a normal checkout and a file "gitdir: …" in a worktree.
    private static func gitDirectory(in directory: URL) -> URL? {
        let dotGit = directory.appending(path: ".git")
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: dotGit.path, isDirectory: &isDirectory) else { return nil }
        if isDirectory.boolValue { return dotGit }
        guard let text = try? String(contentsOf: dotGit, encoding: .utf8),
              let line = text.split(separator: "\n").first, line.hasPrefix("gitdir:")
        else { return nil }
        return resolve(line.dropFirst("gitdir:".count), relativeTo: directory)
    }

    private static func repositoryName(gitDir: URL, workTree: URL) -> String {
        // A worktree's git directory names the shared one in `commondir`.
        let common = (try? String(contentsOf: gitDir.appending(path: "commondir"), encoding: .utf8))
            .map { resolve($0[...], relativeTo: gitDir) } ?? gitDir
        guard common.lastPathComponent == ".git" else { return workTree.lastPathComponent }
        return common.deletingLastPathComponent().lastPathComponent
    }

    /// The checked-out branch, or the short commit when HEAD is detached.
    private static func branch(gitDir: URL) -> String? {
        guard let head = try? String(contentsOf: gitDir.appending(path: "HEAD"), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines), !head.isEmpty
        else { return nil }
        if head.hasPrefix("ref: refs/heads/") { return String(head.dropFirst("ref: refs/heads/".count)) }
        return String(head.prefix(7))
    }

    private static func resolve(_ path: Substring, relativeTo base: URL) -> URL {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = trimmed.hasPrefix("/") ? URL(filePath: trimmed) : base.appending(path: trimmed)
        return url.standardizedFileURL
    }
}
