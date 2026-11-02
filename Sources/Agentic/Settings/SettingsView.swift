import AgenticCore
import SwiftUI

/// Settings window, opened from the menu bar icon or the gear in the Home tab.
struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("Allgemein", systemImage: "gearshape") { GeneralSettings() }
            Tab("Tabs", systemImage: "rectangle.3.group") { TabSettings() }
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
            DisplayPicker()
            AppearancePicker()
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

private struct AppearancePicker: View {
    @AppStorage(IslandAppearance.defaultsKey) private var appearance = IslandAppearance.standard.rawValue

    var body: some View {
        Section {
            Picker("Island am Notch", selection: $appearance) {
                ForEach(IslandAppearance.allCases, id: \.self) { option in
                    Text(option.title).tag(option.rawValue)
                }
            }
        } footer: {
            Text("Schwarz bleibt schwarz, aber die beleuchtete Menüleiste daneben wird mit der Helligkeit heller. Angepasst werden die Ränder der Island schmaler und weich, je heller das eingebaute Display ist.")
        }
    }
}

private struct DisplayPicker: View {
    @AppStorage(DisplayChoice.defaultsKey) private var choice = DisplayChoice.builtIn.rawValue
    /// Refreshed when screens are plugged in or out while the settings are open.
    @State private var screens = NSScreen.screens

    var body: some View {
        Section {
            Picker("Bildschirm", selection: $choice) {
                Text("Eingebautes Display").tag(DisplayChoice.builtIn.rawValue)
                Text("Bildschirm mit aktivem Fenster").tag(DisplayChoice.activeWindow.rawValue)
                let externals = screens.filter { !Screens.isBuiltIn($0) }
                if !externals.isEmpty {
                    Divider()
                    ForEach(externals, id: \.self) { screen in
                        Text(screen.localizedName).tag(DisplayChoice.display(id: Screens.id(of: screen) ?? "").rawValue)
                    }
                }
                if case .display(let id) = DisplayChoice(rawValue: choice), !screens.contains(where: { Screens.id(of: $0) == id }) {
                    Text("Nicht verbundener Bildschirm").tag(choice)
                }
            }
        } footer: {
            Text("Ohne Notch schwebt die Island als Pille oben mittig. Ist der gewählte Bildschirm nicht verbunden, erscheint sie auf dem eingebauten Display.")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            screens = NSScreen.screens
        }
    }
}
