import AgenticCore
import Carbon.HIToolbox

/// Key names on the user's keyboard layout, so shortcuts show and default to the key
/// with that label (Y and Z swap places on a German keyboard).
@MainActor
enum KeyboardLayout {
    private static let specialKeys: [Int: String] = [
        kVK_Return: "↩", kVK_Tab: "⇥", kVK_Space: "Leertaste", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_Escape: "⎋", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_DownArrow: "↓", kVK_UpArrow: "↑",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
    ]

    static func name(for keyCode: UInt32) -> String {
        specialKeys[Int(keyCode)] ?? character(for: keyCode)?.uppercased() ?? "Taste \(keyCode)"
    }

    /// The key that types `character` without modifiers, if the layout has one.
    static func keyCode(for wanted: Character) -> UInt32? {
        (0..<128).map(UInt32.init).first { code in
            specialKeys[Int(code)] == nil && character(for: code) == String(wanted)
        }
    }

    private static func character(for keyCode: UInt32) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let layout = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        var deadKeyState: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = layout.withUnsafeBytes { bytes in
            UCKeyTranslate(
                bytes.baseAddress!.assumingMemoryBound(to: UCKeyboardLayout.self), UInt16(keyCode),
                UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit),
                &deadKeyState, characters.count, &length, &characters
            )
        }
        guard status == noErr, length > 0 else { return nil }
        let text = String(utf16CodeUnits: characters, count: length)
        return text.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)).isEmpty ? nil : text
    }
}

extension HotKeyCombo {
    /// The shortcut for `answer` from the settings, or the default ⌥⌘Y/N/A.
    @MainActor
    static func current(for answer: QuickAnswer) -> HotKeyCombo {
        if let raw = UserDefaults.standard.string(forKey: defaultsKey(for: answer)),
           let combo = HotKeyCombo(rawValue: raw), combo.isValid {
            return combo
        }
        return standard(for: answer)
    }

    @MainActor
    static func standard(for answer: QuickAnswer) -> HotKeyCombo {
        let fallback: [QuickAnswer: Int] = [.yes: kVK_ANSI_Y, .no: kVK_ANSI_N, .always: kVK_ANSI_A]
        let keyCode = KeyboardLayout.keyCode(for: defaultCharacter(for: answer)) ?? UInt32(fallback[answer] ?? 0)
        return HotKeyCombo(keyCode: keyCode, modifiers: defaultModifiers)
    }

    /// E.g. "⌥⌘Y".
    @MainActor
    var displayName: String { modifierSymbols + KeyboardLayout.name(for: keyCode) }
}
