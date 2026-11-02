import Foundation

/// An agent other than Claude and Codex that talks to the app through `agentic-bridge`
/// or the socket. Its `id` is the `agent` field of its messages.
public struct CustomAgent: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    /// Colour as "#RRGGBB".
    public var color: String

    public init(id: String, name: String, color: String) {
        self.id = id
        self.name = name
        self.color = color
    }

    public static let defaultsKey = "customAgents"
    public static let builtInIDs: Set<String> = ["claude", "codex"]
    /// Colours offered for new agents, in order.
    public static let palette = ["#F5A623", "#4A90E2", "#BD10E0", "#50E3C2", "#E86A92", "#B8E986"]

    public static func decode(_ data: Data?) -> [CustomAgent] {
        guard let data, let agents = try? JSONDecoder().decode([CustomAgent].self, from: data) else { return [] }
        return agents
    }

    public static func encode(_ agents: [CustomAgent]) -> Data {
        (try? JSONEncoder().encode(agents)) ?? Data("[]".utf8)
    }

    /// Why `id` cannot name a new agent, or nil if it can. IDs are short and shell-safe
    /// because they appear in bridge calls.
    public static func problem(withID id: String, existing: [CustomAgent]) -> String? {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-_")
        if id.isEmpty { return "Bitte eine Kennung eingeben." }
        if id.unicodeScalars.contains(where: { !allowed.contains($0) }) {
            return "Nur Kleinbuchstaben, Ziffern, - und _."
        }
        if builtInIDs.contains(id) { return "„\(id)“ ist schon eingebaut." }
        if existing.contains(where: { $0.id == id }) { return "„\(id)“ gibt es schon." }
        return nil
    }

    /// RGB components 0…1 of `color`, nil if it is not "#RRGGBB".
    public var rgb: (red: Double, green: Double, blue: Double)? {
        guard color.count == 7, color.hasPrefix("#"), let value = UInt32(color.dropFirst(), radix: 16) else { return nil }
        return (Double(value >> 16 & 0xFF) / 255, Double(value >> 8 & 0xFF) / 255, Double(value & 0xFF) / 255)
    }

    public static func hex(red: Double, green: Double, blue: Double) -> String {
        let byte = { (value: Double) in Int((min(max(value, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(red), byte(green), byte(blue))
    }
}
