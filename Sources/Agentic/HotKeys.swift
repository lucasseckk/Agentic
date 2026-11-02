import AgenticCore
import Carbon.HIToolbox

/// Global shortcuts that answer the oldest request without leaving the terminal.
/// Carbon hot keys need no Accessibility permission. They are only registered while
/// a request waits, so the key combinations stay free for other apps otherwise.
/// Changes in the settings apply immediately.
@MainActor
final class HotKeys {
    private static let signature: OSType = 0x4147_4E54 // "AGNT"

    private let onAnswer: (QuickAnswer) -> Void
    private var registered: [EventHotKeyRef] = []
    private var registeredCombos: [HotKeyCombo] = []
    private var handler: EventHandlerRef?
    private var defaultsObserver: NSObjectProtocol?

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
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.reloadIfChanged() }
        }
    }

    private var currentCombos: [HotKeyCombo] {
        QuickAnswer.allCases.map(HotKeyCombo.current(for:))
    }

    private func reloadIfChanged() {
        guard isEnabled, currentCombos != registeredCombos else { return }
        unregister()
        register()
    }

    var isEnabled = false {
        didSet {
            guard isEnabled != oldValue else { return }
            isEnabled ? register() : unregister()
        }
    }

    private func register() {
        registeredCombos = currentCombos
        for (index, combo) in registeredCombos.enumerated() {
            var reference: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(index))
            if RegisterEventHotKey(combo.keyCode, combo.modifiers, id, GetApplicationEventTarget(), 0, &reference) == noErr,
               let reference {
                registered.append(reference)
            }
        }
    }

    private func unregister() {
        registered.forEach { UnregisterEventHotKey($0) }
        registered.removeAll()
        registeredCombos.removeAll()
    }

    private func handle(_ id: UInt32) {
        guard QuickAnswer.allCases.indices.contains(Int(id)) else { return }
        onAnswer(QuickAnswer.allCases[Int(id)])
    }
}
