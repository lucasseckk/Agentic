import AgenticCore
import Carbon.HIToolbox

/// Global shortcuts that answer the oldest request without leaving the terminal.
/// Carbon hot keys need no Accessibility permission. They are only registered while
/// a request waits, so the key combinations stay free for other apps otherwise.
@MainActor
final class HotKeys {
    private static let signature: OSType = 0x4147_4E54 // "AGNT"
    private static let modifiers = UInt32(cmdKey | optionKey)
    /// ⌥⌘Y, ⌥⌘N, ⌥⌘A; configurable later in the settings (#13).
    private static let keyCodes: [QuickAnswer: Int] = [.yes: kVK_ANSI_Y, .no: kVK_ANSI_N, .always: kVK_ANSI_A]

    private let onAnswer: (QuickAnswer) -> Void
    private var registered: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?

    init(onAnswer: @escaping (QuickAnswer) -> Void) {
        self.onAnswer = onAnswer
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            var hotKeyID = EventHotKeyID()
            GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID
            )
            guard let userData else { return OSStatus(eventNotHandledErr) }
            let hotKeys = Unmanaged<HotKeys>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated { hotKeys.handle(hotKeyID.id) }
            return noErr
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    var isEnabled = false {
        didSet {
            guard isEnabled != oldValue else { return }
            isEnabled ? register() : unregister()
        }
    }

    private func register() {
        for (index, answer) in QuickAnswer.allCases.enumerated() {
            guard let keyCode = Self.keyCodes[answer] else { continue }
            var reference: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(index))
            if RegisterEventHotKey(UInt32(keyCode), Self.modifiers, id, GetApplicationEventTarget(), 0, &reference) == noErr,
               let reference {
                registered.append(reference)
            }
        }
    }

    private func unregister() {
        registered.forEach { UnregisterEventHotKey($0) }
        registered.removeAll()
    }

    private func handle(_ id: UInt32) {
        guard QuickAnswer.allCases.indices.contains(Int(id)) else { return }
        onAnswer(QuickAnswer.allCases[Int(id)])
    }
}
