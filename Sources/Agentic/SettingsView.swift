import SwiftUI

/// Placeholder until the settings window is built (issue #13).
struct SettingsView: View {
    var body: some View {
        ContentUnavailableView("Einstellungen", systemImage: "gearshape", description: Text("Folgen in einem späteren Issue."))
            .frame(width: 420, height: 260)
            .onAppear { NSApp.activate() }
    }
}
