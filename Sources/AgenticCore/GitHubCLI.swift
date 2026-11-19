import Foundation

/// Where Agentic finds the GitHub CLI: only fixed Homebrew paths, never the inherited
/// `PATH`, so a manipulated environment cannot slip in another program (#80).
public enum GitHubCLI {
    /// Homebrew on Apple Silicon and on Intel.
    public static let candidatePaths = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"]

    /// The first candidate that passes `isTrusted`, or nil when there is no trusted `gh`.
    public static func path(isTrusted: (String) -> Bool = isTrustedExecutable(atPath:)) -> String? {
        candidatePaths.first(where: isTrusted)
    }

    /// An executable file (after resolving Homebrew's link into its Cellar) owned by root
    /// or the current user and writable by nobody else.
    public static func isTrustedExecutable(atPath path: String) -> Bool {
        let resolved = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        guard FileManager.default.isExecutableFile(atPath: resolved),
              let attributes = try? FileManager.default.attributesOfItem(atPath: resolved),
              attributes[.type] as? FileAttributeType == .typeRegular,
              let owner = (attributes[.ownerAccountID] as? NSNumber)?.uint32Value,
              let permissions = (attributes[.posixPermissions] as? NSNumber)?.intValue
        else { return false }
        return isTrusted(owner: owner, permissions: permissions, currentUser: getuid())
    }

    public static func isTrusted(owner: uid_t, permissions: Int, currentUser: uid_t) -> Bool {
        (owner == 0 || owner == currentUser) && permissions & 0o022 == 0
    }
}
