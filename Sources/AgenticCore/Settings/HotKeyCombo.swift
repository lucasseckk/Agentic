import Foundation

/// A global shortcut: a virtual key code plus Carbon modifier flags, as
/// `RegisterEventHotKey` expects them.
public struct HotKeyCombo: Hashable, Sendable {
    public var keyCode: UInt32
    public var modifiers: UInt32

    /// Carbon modifier flags (`cmdKey`, `shiftKey`, `optionKey`, `controlKey`).
    public enum Modifier {
        public static let command: UInt32 = 1 << 8
        public static let shift: UInt32 = 1 << 9
        public static let option: UInt32 = 1 << 11
        public static let control: UInt32 = 1 << 12
    }

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// A global shortcut needs ⌘, ⌥ or ⌃, otherwise it would swallow normal typing.
    public var isValid: Bool {
        modifiers & (Modifier.command | Modifier.option | Modifier.control) != 0
    }

    /// The modifiers in macOS menu order, e.g. "⌥⌘".
    public var modifierSymbols: String {
        [(Modifier.control, "⌃"), (Modifier.option, "⌥"), (Modifier.shift, "⇧"), (Modifier.command, "⌘")]
            .filter { modifiers & $0.0 != 0 }
            .map(\.1)
            .joined()
    }

    /// Stored form in the defaults, e.g. "16 2304".
    public var rawValue: String { "\(keyCode) \(modifiers)" }

    public init?(rawValue: String) {
        let parts = rawValue.split(separator: " ").compactMap { UInt32($0) }
        guard parts.count == 2 else { return nil }
        self.init(keyCode: parts[0], modifiers: parts[1])
    }

    /// Defaults key for the shortcut of `answer`.
    public static func defaultsKey(for answer: QuickAnswer) -> String { "hotkey.\(answer.rawValue)" }

    /// The character each answer uses by default, always with ⌥⌘.
    public static func defaultCharacter(for answer: QuickAnswer) -> Character {
        switch answer {
        case .yes: "y"
        case .no: "n"
        case .always: "a"
        }
    }

    public static let defaultModifiers = Modifier.option | Modifier.command
}
