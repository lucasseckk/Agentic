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
        }
        .frame(width: 500)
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
    @AppStorage(IslandAppearance.defaultsKey) private var appearance = IslandAppearance.standard.rawValue

    var body: some View {
        Form {
            Section("Island") {
                DisplayPicker()
                Picker(selection: $appearance) {
                    ForEach(IslandAppearance.allCases, id: \.self) { option in
                        Text(option.title).tag(option.rawValue)
                    }
                } label: {
                    Label("Darstellung", systemImage: "sun.max")
                }
                .help("Bei hoher Helligkeit werden die Ränder schmaler und weich, damit die Island weniger absticht.")
            }
            Section {
                Stepper(value: $timeout, in: AgenticDefaults.requestTimeoutRange, step: 30) {
                    LabeledContent {
                        Text(Duration.seconds(timeout), format: .units(allowed: [.minutes, .seconds], width: .abbreviated))
                            .monospacedDigit()
                    } label: {
                        Label("Zeit für eine Antwort", systemImage: "timer")
                    }
                }
            } header: {
                Text("Anfragen")
            } footer: {
                Text("Danach wird die Anfrage abgebrochen.")
            }
        }
        .formStyle(.grouped)
        .frame(height: 300)
    }
}

private struct DisplayPicker: View {
    @AppStorage(DisplayChoice.defaultsKey) private var choice = DisplayChoice.builtIn.rawValue
    /// Refreshed when screens are plugged in or out while the settings are open.
    @State private var screens = NSScreen.screens

    var body: some View {
        Picker(selection: $choice) {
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
        } label: {
            Label("Bildschirm", systemImage: "display")
        }
        .help("Ohne Notch schwebt die Island als Pille. Ist der Bildschirm nicht verbunden, nimmt sie das eingebaute Display.")
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            screens = NSScreen.screens
        }
    }
}
