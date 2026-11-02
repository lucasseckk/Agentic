import Foundation

/// The agent session a message belongs to.
public struct SessionInfo: Codable, Equatable, Sendable {
    /// Agent type: "claude", "codex" or the name of a custom agent.
    public var agent: String
    public var sessionID: String
    /// Working directory of the session; its last path component is the project name.
    public var cwd: String
    /// Terminal device of the session, e.g. "/dev/ttys003", to bring its window forward.
    public var tty: String?
    /// What the island calls the session, e.g. "Agentic · main". Optional; without it the
    /// island shows the last path component of `cwd`.
    public var label: String?

    public init(agent: String, sessionID: String, cwd: String, tty: String? = nil, label: String? = nil) {
        self.agent = agent
        self.sessionID = sessionID
        self.cwd = cwd
        self.tty = tty
        self.label = label
    }

    /// The label, else the working directory's name, else the agent.
    public var displayName: String {
        if let label, !label.isEmpty { return label }
        let name = URL(filePath: cwd).lastPathComponent
        return name.isEmpty || name == "/" ? agent : name
    }
}

/// Something that happened in a session; sent without waiting for an answer.
public struct SessionEvent: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case started
        case promptSubmitted
        case toolStarted
        case stopped
        case ended
    }

    public var session: SessionInfo
    public var kind: Kind
    /// E.g. the tool name for `toolStarted`.
    public var detail: String?
    public var date: Date

    public init(session: SessionInfo, kind: Kind, detail: String? = nil, date: Date = .now) {
        self.session = session
        self.kind = kind
        self.detail = detail
        self.date = date
    }
}

/// A question the agent waits on: a permission or a choice between options.
public struct PermissionRequest: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var session: SessionInfo
    /// Short headline, e.g. the tool name ("Bash").
    public var title: String
    /// What exactly is asked, e.g. the command or file path.
    public var detail: String?
    /// Options of a choice question; empty for a plain permission request.
    public var options: [String]
    public var date: Date
    /// What "always allow" would store, checked by the hook (#78); nil hides that answer.
    public var alwaysAllowScope: String?

    public init(
        id: UUID = UUID(), session: SessionInfo, title: String, detail: String? = nil, options: [String] = [],
        date: Date = .now, alwaysAllowScope: String? = nil
    ) {
        self.id = id
        self.session = session
        self.title = title
        self.detail = detail
        self.options = options
        self.date = date
        self.alwaysAllowScope = alwaysAllowScope
    }
}

/// The user's answer to a `PermissionRequest`.
public enum PermissionDecision: Equatable, Sendable {
    case allow
    case deny
    case allowAlways
    case denyWithReason(String)
    /// Index into `PermissionRequest.options`.
    case choose(Int)
}

/// One line on the socket from a bridge to the app.
public enum BridgeMessage: Equatable, Sendable {
    case event(SessionEvent)
    case request(PermissionRequest)
}

/// The app's answer line to a `BridgeMessage.request`.
public struct PermissionResponse: Codable, Equatable, Sendable {
    public var requestID: UUID
    public var decision: PermissionDecision

    public init(requestID: UUID, decision: PermissionDecision) {
        self.requestID = requestID
        self.decision = decision
    }
}

extension PermissionDecision: Codable {
    private enum CodingKeys: String, CodingKey {
        case type, reason, index
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .type) {
        case "allow": self = .allow
        case "deny": self = .deny
        case "allowAlways": self = .allowAlways
        case "denyWithReason": self = .denyWithReason(try container.decode(String.self, forKey: .reason))
        case "choose": self = .choose(try container.decode(Int.self, forKey: .index))
        case let type:
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Unknown decision \(type)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .allow: try container.encode("allow", forKey: .type)
        case .deny: try container.encode("deny", forKey: .type)
        case .allowAlways: try container.encode("allowAlways", forKey: .type)
        case .denyWithReason(let reason):
            try container.encode("denyWithReason", forKey: .type)
            try container.encode(reason, forKey: .reason)
        case .choose(let index):
            try container.encode("choose", forKey: .type)
            try container.encode(index, forKey: .index)
        }
    }
}

extension BridgeMessage: Codable {
    private enum CodingKeys: String, CodingKey {
        case type, event, request
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .type) {
        case "event": self = .event(try container.decode(SessionEvent.self, forKey: .event))
        case "request": self = .request(try container.decode(PermissionRequest.self, forKey: .request))
        case let type:
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Unknown message \(type)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .event(let event):
            try container.encode("event", forKey: .type)
            try container.encode(event, forKey: .event)
        case .request(let request):
            try container.encode("request", forKey: .type)
            try container.encode(request, forKey: .request)
        }
    }
}

/// JSON coding shared by app and bridge: one object per line, ISO 8601 dates.
public enum BridgeCoding {
    public static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(value)
    }

    public static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(type, from: data)
    }
}
