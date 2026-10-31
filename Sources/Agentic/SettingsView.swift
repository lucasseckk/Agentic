import SwiftUI

/// Settings window. Only the hook setup exists so far; the full window follows in #13.
struct SettingsView: View {
    var body: some View {
        Form {
            ClaudeHookSection()
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .onAppear { NSApp.activate() }
    }
}

private struct ClaudeHookSection: View {
    @State private var setup = ClaudeHookSetup()
    @State private var pendingChange: PendingChange?

    private enum PendingChange: Identifiable {
        case install, uninstall
        var id: Self { self }
    }

    var body: some View {
        Section("Claude Code") {
            LabeledContent("Hooks") {
                Text(setup.isInstalled ? "eingerichtet" : "nicht eingerichtet")
                    .foregroundStyle(setup.isInstalled ? .green : .secondary)
            }
            HStack {
                Button(setup.isInstalled ? "Hooks aktualisieren …" : "Hooks einrichten …") { pendingChange = .install }
                if setup.isInstalled {
                    Button("Hooks entfernen …", role: .destructive) { pendingChange = .uninstall }
                }
            }
            if let backup = setup.lastBackupURL {
                Text("Backup: \(backup.path)").font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
            if let error = setup.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
        .onAppear { setup.refresh() }
        .sheet(item: $pendingChange) { change in
            HookPreview(
                title: change == .install ? "Hooks einrichten" : "Hooks entfernen",
                fileURL: setup.settingsURL,
                content: change == .install ? setup.previewInstall() : setup.previewUninstall(),
                onConfirm: {
                    change == .install ? setup.install() : setup.uninstall()
                    pendingChange = nil
                },
                onCancel: { pendingChange = nil }
            )
        }
    }
}

/// Shows the complete new settings file before anything is written.
private struct HookPreview: View {
    let title: String
    let fileURL: URL
    let content: String
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            Text("So sieht \(fileURL.path) danach aus. Vorher wird ein Backup angelegt; andere Einstellungen und Hooks bleiben erhalten.")
                .font(.callout)
                .foregroundStyle(.secondary)
            ScrollView {
                Text(content)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
            .background(.quaternary, in: .rect(cornerRadius: 6))
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel, action: onCancel).keyboardShortcut(.cancelAction)
                Button("Übernehmen", action: onConfirm).keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 560, height: 480)
    }
}
