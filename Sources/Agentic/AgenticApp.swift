import SwiftUI

@main
struct AgenticApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            SettingsLink {
                Text("Einstellungen …")
            }
            .keyboardShortcut(",")
            Divider()
            Button("Agentic beenden") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        } label: {
            Image(nsImage: MenuBarIcon.image)
        }

        Settings {
            SettingsView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var islandController: IslandController?
    private var agentHub: AgentHub?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // No Dock icon, also when started via `swift run` without Info.plist.
        NSApp.setActivationPolicy(.accessory)
        let hub = AgentHub()
        agentHub = hub
        islandController = IslandController(hub: hub)
    }

    func applicationWillTerminate(_ notification: Notification) {
        agentHub?.stop()
    }
}
