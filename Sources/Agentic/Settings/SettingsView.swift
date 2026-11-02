import AgenticCore
import SwiftUI

/// Settings window, opened from the menu bar icon or the gear in the Home tab.
struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("Allgemein", systemImage: "gearshape") { GeneralSettings() }
            Tab("Agents", systemImage: "person.2") { AgentSettings() }
            Tab("Kürzel", systemImage: "keyboard") { ShortcutSettings() }
            Tab("Home", systemImage: "house") { HomeSettings() }
            Tab("Hooks", systemImage: "link") { HookSettings() }
        }
        .frame(width: 520)
        .frame(minHeight: 360)
        .background(ActiveSpaceWindow())
        .onAppear { NSApp.activate() }
    }
}

/// Opens the settings on the space the user is on, also over a full-screen app,
/// instead of switching to the desktop the window was first created on.
private struct ActiveSpaceWindow: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { WindowHook() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class WindowHook: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            window.collectionBehavior.formUnion([.moveToActiveSpace, .fullScreenAuxiliary])
            window.orderFrontRegardless()
        }
    }
}

private struct GeneralSettings: View {
    @AppStorage(AgenticDefaults.requestTimeoutKey, store: AgenticDefaults.store)
    private var timeout = AgenticDefaults.defaultRequestTimeout

    var body: some View {
        Form {
            Section {
                Stepper(value: $timeout, in: AgenticDefaults.requestTimeoutRange, step: 30) {
                    LabeledContent("Zeit für eine Antwort") {
                        Text(Duration.seconds(timeout), format: .units(allowed: [.minutes, .seconds], width: .abbreviated))
                            .monospacedDigit()
                    }
                }
            } footer: {
                Text("Danach geht die Figur und die Anfrage wird abgebrochen: Claude hält an wie bei ESC, Codex bekommt eine Ablehnung mit der Bitte anzuhalten. Gilt sofort, auch für bereits eingerichtete Hooks.")
            }
        }
        .formStyle(.grouped)
    }
}

private struct AgentSettings: View {
    @AppStorage("tab.agent1") private var agent1 = "claude"
    @AppStorage("tab.agent2") private var agent2 = "codex"

    var body: some View {
        Form {
            AgentPicker(title: IslandTab.agent1.title, agent: $agent1)
            AgentPicker(title: IslandTab.agent2.title, agent: $agent2)
            Section {
                if agent1 == agent2 {
                    Text("Beide Tabs zeigen denselben Agent. Anfragen erscheinen nur in Agent 1.")
                        .foregroundStyle(.orange)
                }
                Text("Eigene Agents melden sich über agentic-bridge mit ihrem Namen im Feld „agent“ (siehe docs/protocol.md). Trage hier denselben Namen ein.")
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
        }
        .formStyle(.grouped)
    }
}

private struct AgentPicker: View {
    let title: String
    @Binding var agent: String

    private enum Kind: Hashable { case claude, codex, custom }

    private var kind: Binding<Kind> {
        Binding {
            switch agent {
            case "claude": .claude
            case "codex": .codex
            default: .custom
            }
        } set: { kind in
            switch kind {
            case .claude: agent = "claude"
            case .codex: agent = "codex"
            case .custom: agent = "mein-agent"
            }
        }
    }

    var body: some View {
        Section(title) {
            Picker("Agent", selection: kind) {
                Text("Claude").tag(Kind.claude)
                Text("Codex").tag(Kind.codex)
                Text("Eigener Agent").tag(Kind.custom)
            }
            if kind.wrappedValue == .custom {
                TextField("Name", text: $agent, prompt: Text("z. B. mein-agent"))
            }
        }
    }
}
