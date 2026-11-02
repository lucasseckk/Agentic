import AgenticCore
import Foundation

// agentic-bridge: hands session events and permission requests from agents to the app.
// See docs/protocol.md. Exit codes: 0 ok, 2 app not running, 3 timeout, 64 usage, 1 other.

let usage = """
    Usage:
      agentic-bridge event   --agent A --session S --cwd DIR --kind KIND [--detail TEXT] [--tty DEV] [--label NAME]
      agentic-bridge request --agent A --session S --cwd DIR --title TEXT [--detail TEXT] [--label NAME]
                             [--option TEXT]... [--timeout SECONDS]
      agentic-bridge send    [--timeout SECONDS]   (reads one protocol message from stdin)
      agentic-bridge claude-hook [--timeout SECONDS]   (Claude Code hook, JSON on stdin)
      agentic-bridge codex-hook  [--timeout SECONDS]   (Codex hook, JSON on stdin)

    KIND: started, promptSubmitted, toolStarted, stopped, ended
    --tty defaults to the controlling terminal of the bridge process.
    --label names the session in the island; default "Repo · Branch" when DIR is in a Git checkout.
    `request` and `send` print the decision as JSON to stdout.
    Exit codes: 0 ok, 2 app not running, 3 timeout, 64 usage, 1 other error.
    """

enum ExitCode {
    static let failure: Int32 = 1
    static let appNotRunning: Int32 = 2
    static let timedOut: Int32 = 3
    static let usage: Int32 = 64
}

struct UsageError: Error {
    var message: String
}

/// Parses `--name value` pairs; `--option` may repeat.
struct Options {
    private var values: [String: [String]] = [:]

    init(_ arguments: ArraySlice<String>) throws {
        var iterator = arguments.makeIterator()
        while let flag = iterator.next() {
            guard flag.hasPrefix("--"), let value = iterator.next() else {
                throw UsageError(message: "Unexpected argument \(flag)")
            }
            values[String(flag.dropFirst(2)), default: []].append(value)
        }
    }

    func optional(_ name: String) -> String? { values[name]?.last }
    func all(_ name: String) -> [String] { values[name] ?? [] }

    func required(_ name: String) throws -> String {
        guard let value = optional(name) else { throw UsageError(message: "Missing --\(name)") }
        return value
    }

    func timeout() throws -> TimeInterval {
        guard let text = optional("timeout") else { return AgenticDefaults.requestTimeout }
        guard let seconds = TimeInterval(text), seconds > 0 else { throw UsageError(message: "Invalid --timeout \(text)") }
        return seconds
    }

    func session() throws -> SessionInfo {
        let cwd = try required("cwd")
        return SessionInfo(
            agent: try required("agent"), sessionID: try required("session"), cwd: cwd,
            tty: optional("tty") ?? ControllingTerminal.path,
            label: optional("label") ?? GitRepository.label(forDirectory: cwd)
        )
    }
}

func printDecision(_ decision: PermissionDecision) throws {
    FileHandle.standardOutput.write(try BridgeCoding.encode(decision) + Data("\n".utf8))
}

func run(_ arguments: [String]) throws {
    guard let command = arguments.first else { throw UsageError(message: "Missing command") }
    let client = BridgeClient()

    switch command {
    case "event":
        let options = try Options(arguments.dropFirst())
        let kindName = try options.required("kind")
        guard let kind = SessionEvent.Kind(rawValue: kindName) else { throw UsageError(message: "Unknown --kind \(kindName)") }
        try client.send(SessionEvent(session: options.session(), kind: kind, detail: options.optional("detail")))

    case "request":
        let options = try Options(arguments.dropFirst())
        let request = try PermissionRequest(
            session: options.session(),
            title: options.required("title"),
            detail: options.optional("detail"),
            options: options.all("option")
        )
        try printDecision(client.ask(request, timeout: options.timeout()))

    case "send":
        let options = try Options(arguments.dropFirst())
        let input = FileHandle.standardInput.readDataToEndOfFile()
        switch try BridgeCoding.decode(BridgeMessage.self, from: input) {
        case .event(let event): try client.send(event)
        case .request(let request): try printDecision(client.ask(request, timeout: options.timeout()))
        }

    case let command where HookDialect.allCases.contains { $0.subcommand == command }:
        // Must never fail the hook; problems fall back to the agent's own prompt.
        let dialect = HookDialect.allCases.first { $0.subcommand == command }!
        let options = try Options(arguments.dropFirst())
        let input = FileHandle.standardInput.readDataToEndOfFile()
        if let output = AgentHook.handle(input, dialect: dialect, client: client, timeout: try options.timeout()) {
            FileHandle.standardOutput.write(output + Data("\n".utf8))
        }

    case "-h", "--help", "help":
        print(usage)

    default:
        throw UsageError(message: "Unknown command \(command)")
    }
}

do {
    try run(Array(CommandLine.arguments.dropFirst()))
} catch let error as UsageError {
    FileHandle.standardError.write(Data("agentic-bridge: \(error.message)\n\n\(usage)\n".utf8))
    exit(ExitCode.usage)
} catch BridgeError.appNotRunning {
    exit(ExitCode.appNotRunning)
} catch BridgeError.timedOut {
    exit(ExitCode.timedOut)
} catch {
    FileHandle.standardError.write(Data("agentic-bridge: \(error)\n".utf8))
    exit(ExitCode.failure)
}
