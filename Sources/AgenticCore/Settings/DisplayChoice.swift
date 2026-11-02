/// The screen the island appears on.
public enum DisplayChoice: Hashable, Sendable {
    /// The built-in display with the notch (default).
    case builtIn
    /// The screen of the frontmost window, following the user.
    case activeWindow
    /// A specific screen, identified by its display UUID.
    case display(id: String)

    public static let defaultsKey = "display"

    /// A connected screen as the choice sees it.
    public struct Screen: Equatable, Sendable {
        public var id: String
        public var isBuiltIn: Bool

        public init(id: String, isBuiltIn: Bool) {
            self.id = id
            self.isBuiltIn = isBuiltIn
        }
    }

    public init(rawValue: String?) {
        switch rawValue {
        case "activeWindow": self = .activeWindow
        case let value? where value.hasPrefix("display:"): self = .display(id: String(value.dropFirst("display:".count)))
        default: self = .builtIn
        }
    }

    public var rawValue: String {
        switch self {
        case .builtIn: "builtIn"
        case .activeWindow: "activeWindow"
        case .display(let id): "display:\(id)"
        }
    }

    /// Index of the screen to use. Falls back to the built-in display, or the first
    /// screen with the lid closed, when the chosen one is not connected.
    public func screenIndex(in screens: [Screen], activeScreenID: String?) -> Int? {
        guard !screens.isEmpty else { return nil }
        let fallback = screens.firstIndex(where: \.isBuiltIn) ?? 0
        let wanted: String? = switch self {
        case .builtIn: nil
        case .activeWindow: activeScreenID
        case .display(let id): id
        }
        return wanted.flatMap { id in screens.firstIndex { $0.id == id } } ?? fallback
    }
}
