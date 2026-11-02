import Foundation

/// "Always allow" for Codex (#91). Codex hooks cannot store permissions (`updatedPermissions`
/// fails closed), so Agentic keeps its own rules and the bridge answers matching requests
/// before they reach the island.
///
/// A rule covers one project folder and either a command prefix (`git status`, `swift build`)
/// or file edits inside the project. Commands with shell syntax that could smuggle in a second
/// command (`;`, `&&`, `|`, `$(…)`, redirects …) never match and never get a rule, and
/// commands that can run anything (`sh`, `sudo`, `python`, `rm` …) are always asked.
public struct CodexAllowRule: Codable, Equatable, Hashable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        case command
        case fileEdits
    }

    public let kind: Kind
    /// The command words the rule allows, e.g. ["git", "status"]; empty for file edits.
    public let prefix: [String]
    /// The project folder the rule is limited to (it and everything below).
    public let directory: String

    public init(kind: Kind, prefix: [String], directory: String) {
        self.kind = kind
        self.prefix = prefix
        self.directory = directory
    }

    public var id: String { "\(kind.rawValue)|\(directory)|\(prefix.joined(separator: " "))" }

    /// Shown in the island and in the settings, e.g. "git status … in Agentic".
    public var title: String {
        let folder = URL(filePath: directory).lastPathComponent
        switch kind {
        case .command: return "\(prefix.joined(separator: " ")) … in \(folder)"
        case .fileEdits: return "Dateiänderungen in \(folder)"
        }
    }

    /// The rule "always allow" would store for this request, or nil if none may be offered.
    public static func candidate(toolName: String, toolInput: [String: Any], cwd: String) -> CodexAllowRule? {
        guard cwd.hasPrefix("/") else { return nil }
        let directory = URL(filePath: cwd).standardizedFileURL.path
        switch toolName {
        case "Bash":
            guard let words = commandWords(toolInput["command"]), let prefix = prefix(of: words) else { return nil }
            return CodexAllowRule(kind: .command, prefix: prefix, directory: directory)
        case "apply_patch", "Edit", "Write":
            guard let patch = toolInput["command"] as? String,
                  let paths = patchPaths(patch), !paths.isEmpty,
                  paths.allSatisfy({ isInside(resolve($0, cwd: directory), directory) })
            else { return nil }
            return CodexAllowRule(kind: .fileEdits, prefix: [], directory: directory)
        default:
            return nil
        }
    }

    /// Whether this stored rule allows `candidate`, the rule the request would get.
    public func covers(_ candidate: CodexAllowRule, words: [String]?) -> Bool {
        guard kind == candidate.kind, isInside(candidate.directory, directory) else { return false }
        switch kind {
        case .fileEdits: return true
        case .command: return !prefix.isEmpty && (words.map { $0.starts(with: prefix) } ?? false)
        }
    }

    // MARK: Commands

    /// Commands that run arbitrary code, delete, escalate or reach other machines are asked
    /// every time, however often they were allowed.
    static let neverAlways: Set<String> = [
        "sudo", "su", "doas", "rm", "rmdir", "dd", "mkfs", "diskutil", "chmod", "chown", "chflags",
        "sh", "bash", "zsh", "fish", "dash", "ksh", "csh", "tcsh", "env", "eval", "exec", "command", "builtin",
        "xargs", "nohup", "time", "watch", "find", "sed", "awk", "perl", "python", "python3", "ruby",
        "node", "deno", "bun", "npx", "osascript", "swift-sh", "open", "curl", "wget", "ssh", "scp", "sftp",
        "rsync", "nc", "security", "launchctl", "defaults", "kill", "pkill", "killall", "crontab", "tee",
    ]

    /// Subcommands that delete or can do anything; also asked every time.
    static let neverAlwaysSubcommands: Set<[String]> = [
        ["git", "reset"], ["git", "clean"], ["git", "rm"], ["git", "config"], ["git", "filter-branch"],
        ["gh", "api"], ["gh", "alias"], ["gh", "extension"], ["gh", "repo"], ["gh", "secret"], ["gh", "auth"],
        ["swift", "run"], ["npm", "exec"], ["npm", "run"], ["make"],
    ]

    /// Unquoted characters that chain, substitute, redirect, glob or escape shell code.
    private static let shellSyntax: Set<Character> = [
        ";", "&", "|", "`", "$", "<", ">", "(", ")", "{", "}", "[", "]", "*", "?", "!", "~", "\\", "#",
    ]

    /// The words of a shell command, or nil if it uses any shell syntax beyond plain words and
    /// quotes. Codex may send the command as a string or as argv, also wrapped in `bash -lc "…"`.
    static func commandWords(_ command: Any?) -> [String]? {
        let words: [String]
        if let argv = command as? [String] {
            words = argv
            // argv words are passed as they are, but must not hide shell code themselves.
            guard argv.allSatisfy({ !$0.contains(where: { shellSyntax.contains($0) || $0.isNewline }) }) || isShellWrapper(argv)
            else { return nil }
        } else if let command = command as? String, let split = split(command) {
            words = split
        } else {
            return nil
        }
        if isShellWrapper(words) { return commandWords(words[2]) }
        // Leading `VAR=value` assignments change what a command does; ask for those.
        guard let first = words.first, !first.contains("=") else { return nil }
        return words
    }

    private static func isShellWrapper(_ words: [String]) -> Bool {
        words.count == 3 && ["bash", "zsh", "sh"].contains(URL(filePath: words[0]).lastPathComponent)
            && ["-c", "-lc"].contains(words[1])
    }

    /// Splits like the shell does for plain words, '…' and "…"; nil for anything else
    /// (also `$`, backticks and backslashes inside double quotes, and line breaks).
    private static func split(_ command: String) -> [String]? {
        var words: [String] = []
        var current = ""
        var inWord = false
        var quote: Character?
        for character in command {
            if let open = quote {
                if character == open {
                    quote = nil
                } else if open == "\"", ["$", "`", "\\"].contains(character) {
                    return nil
                } else {
                    current.append(character)
                }
            } else if character == "'" || character == "\"" {
                quote = character
                inWord = true
            } else if character.isNewline || shellSyntax.contains(character) {
                return nil
            } else if character.isWhitespace {
                if inWord { words.append(current) }
                current = ""
                inWord = false
            } else {
                current.append(character)
                inWord = true
            }
        }
        guard quote == nil else { return nil }
        if inWord { words.append(current) }
        return words.isEmpty ? nil : words
    }

    /// Program plus subcommand (`git status`), or just the program if the second word is an
    /// option or a path; nil for commands that must always be asked.
    static func prefix(of words: [String]) -> [String]? {
        guard let program = words.first, !program.contains("/"), !neverAlways.contains(program) else { return nil }
        var prefix = [program]
        if words.count > 1, let sub = words.dropFirst().first, !sub.hasPrefix("-"), !sub.contains("/"), !sub.contains(".") {
            prefix.append(sub)
        }
        if neverAlwaysSubcommands.contains([program]) || neverAlwaysSubcommands.contains(prefix) { return nil }
        // A program alone would allow every subcommand; only for programs without dangerous ones.
        if prefix.count == 1, ["git", "gh", "npm", "swift", "cargo", "brew", "docker"].contains(program) { return nil }
        return prefix
    }

    // MARK: Patches

    /// The files an `apply_patch` touches, or nil if the patch is not in the expected format.
    static func patchPaths(_ patch: String) -> [String]? {
        let markers = ["*** Add File: ", "*** Update File: ", "*** Delete File: ", "*** Move to: "]
        var paths: [String] = []
        for line in patch.split(whereSeparator: \.isNewline) {
            for marker in markers where line.hasPrefix(marker) {
                let path = line.dropFirst(marker.count).trimmingCharacters(in: .whitespaces)
                guard !path.isEmpty else { return nil }
                paths.append(path)
            }
        }
        return patch.contains("*** Begin Patch") ? paths : nil
    }

    private static func resolve(_ path: String, cwd: String) -> String {
        let absolute = path.hasPrefix("/") ? URL(filePath: path) : URL(filePath: cwd).appending(path: path)
        return absolute.standardizedFileURL.path
    }

    private static func isInside(_ path: String, _ directory: String) -> Bool {
        path == directory || path.hasPrefix(directory.hasSuffix("/") ? directory : directory + "/")
    }

    private func isInside(_ path: String, _ directory: String) -> Bool { Self.isInside(path, directory) }
}

/// The stored Codex rules, a JSON file shared by the app (list, delete) and the bridge
/// (check, add).
public struct CodexAllowRuleStore: Sendable {
    public let url: URL

    public init(url: URL = CodexAllowRuleStore.defaultURL) {
        self.url = url
    }

    public static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "Agentic/codex-allow-rules.json")
    }

    public func load() -> [CodexAllowRule] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([CodexAllowRule].self, from: data)) ?? []
    }

    public func add(_ rule: CodexAllowRule) throws {
        var rules = load()
        guard !rules.contains(rule) else { return }
        rules.append(rule)
        try save(rules)
    }

    public func remove(_ rule: CodexAllowRule) throws {
        try save(load().filter { $0 != rule })
    }

    /// Whether a stored rule allows the request; re-checks the request itself, so a rule
    /// edited by hand cannot allow shell syntax or a blocked command.
    public func allows(toolName: String, toolInput: [String: Any], cwd: String) -> Bool {
        guard let candidate = CodexAllowRule.candidate(toolName: toolName, toolInput: toolInput, cwd: cwd) else { return false }
        let words = CodexAllowRule.commandWords(toolInput["command"])
        return load().contains { $0.covers(candidate, words: words) }
    }

    private func save(_ rules: [CodexAllowRule]) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(rules).write(to: url, options: .atomic)
    }
}
