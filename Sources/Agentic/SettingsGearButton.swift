import SwiftUI

/// Gear that opens the settings window from inside the island.
struct SettingsGearButton: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button {
            NSApp.activate()
            openSettings()
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: Theme.Metrics.iconSize))
                .foregroundStyle(Theme.Colors.textSecondary)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Einstellungen")
    }
}
