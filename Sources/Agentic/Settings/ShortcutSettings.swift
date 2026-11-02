import AgenticCore
import Carbon.HIToolbox
import SwiftUI

/// Records the global shortcuts that answer the oldest request.
struct ShortcutSettings: View {
    @State private var combos = Dictionary(uniqueKeysWithValues: QuickAnswer.allCases.map { ($0, HotKeyCombo.current(for: $0)) })
    @State private var recording: QuickAnswer?
    @State private var message: String?
    @State private var monitor: Any?

    var body: some View {
        Form {
            Section {
                ForEach(QuickAnswer.allCases, id: \.self) { answer in
                    LabeledContent {
                        HStack {
                            Button(recording == answer ? "Kürzel drücken …" : combo(for: answer).displayName) {
                                recording == answer ? stopRecording() : startRecording(answer)
                            }
                            .frame(minWidth: 130)
                            Button {
                                reset(answer)
                            } label: {
                                Image(systemName: "arrow.counterclockwise")
                            }
                            .help("Standard wiederherstellen")
                            .disabled(combo(for: answer) == .standard(for: answer))
                        }
                    } label: {
                        Label(answer.settingsTitle, systemImage: answer.settingsIcon)
                    }
                }
            } header: {
                Text("Antworten")
            } footer: {
                Text(message ?? "Beantworten die älteste wartende Anfrage. Esc bricht die Aufnahme ab.")
                    .foregroundStyle(message == nil ? Color.secondary : .orange)
            }
        }
        .formStyle(.grouped)
        .frame(height: 300)
        .onDisappear { stopRecording() }
    }

    private func combo(for answer: QuickAnswer) -> HotKeyCombo {
        combos[answer] ?? .standard(for: answer)
    }

    private func startRecording(_ answer: QuickAnswer) {
        stopRecording()
        recording = answer
        message = nil
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated { record(event) }
            return nil
        }
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = nil
    }

    private func record(_ event: NSEvent) {
        guard let answer = recording else { return }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if event.keyCode == UInt16(kVK_Escape), flags.isEmpty {
            stopRecording()
            return
        }
        let combo = HotKeyCombo(keyCode: UInt32(event.keyCode), modifiers: Self.carbonModifiers(flags))
        guard combo.isValid else {
            message = "Bitte mit ⌘, ⌥ oder ⌃ kombinieren, sonst blockiert das Kürzel normales Tippen."
            NSSound.beep()
            return
        }
        if let other = QuickAnswer.allCases.first(where: { $0 != answer && self.combo(for: $0) == combo }) {
            message = "\(combo.displayName) ist schon für „\(other.settingsTitle)“ vergeben."
            NSSound.beep()
            return
        }
        save(combo, for: answer)
        stopRecording()
    }

    private func reset(_ answer: QuickAnswer) {
        UserDefaults.standard.removeObject(forKey: HotKeyCombo.defaultsKey(for: answer))
        combos[answer] = .standard(for: answer)
        message = nil
    }

    private func save(_ combo: HotKeyCombo, for answer: QuickAnswer) {
        UserDefaults.standard.set(combo.rawValue, forKey: HotKeyCombo.defaultsKey(for: answer))
        combos[answer] = combo
    }

    private static func carbonModifiers(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        let mapping: [(NSEvent.ModifierFlags, UInt32)] = [
            (.command, HotKeyCombo.Modifier.command), (.option, HotKeyCombo.Modifier.option),
            (.control, HotKeyCombo.Modifier.control), (.shift, HotKeyCombo.Modifier.shift),
        ]
        return mapping.reduce(0) { flags.contains($1.0) ? $0 | $1.1 : $0 }
    }
}

private extension QuickAnswer {
    var settingsTitle: String {
        switch self {
        case .yes: "Ja"
        case .no: "Nein"
        case .always: "Immer erlauben"
        }
    }

    var settingsIcon: String {
        switch self {
        case .yes: "checkmark.circle"
        case .no: "xmark.circle"
        case .always: "checkmark.seal"
        }
    }
}
