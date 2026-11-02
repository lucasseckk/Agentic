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
