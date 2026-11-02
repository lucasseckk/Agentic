import AgenticCore
import SwiftUI

/// Hook setup for Claude Code and Codex, each with a preview before writing.
struct HookSettings: View {
    var body: some View {
        Form {
            HookSection(dialect: .claude)
            HookSection(dialect: .codex)
        }
        .formStyle(.grouped)
    }
}

private struct HookSection: View {
    @State private var setup: HookSetup
    @State private var pendingChange: PendingChange?

    init(dialect: HookDialect) {
        _setup = State(initialValue: HookSetup(dialect: dialect))
    }

    private enum PendingChange: Identifiable {
        case install, uninstall
        var id: Self { self }
    }

    var body: some View {
        Section(setup.dialect == .claude ? "Claude Code" : "Codex") {
            LabeledContent("Hooks") {
                Text(setup.needsUpdate ? "Aktualisierung empfohlen" : setup.isInstalled ? "eingerichtet" : "nicht eingerichtet")
                    .foregroundStyle(setup.needsUpdate ? .orange : setup.isInstalled ? .green : .secondary)
            }
            HStack {
                Button(setup.isInstalled ? "Hooks aktualisieren …" : "Hooks einrichten …") { pendingChange = .install }
                if setup.isInstalled {
                    Button("Hooks entfernen …", role: .destructive) { pendingChange = .uninstall }
                }
            }
            if setup.dialect == .codex {
                Text("Codex führt neue Hooks erst aus, wenn du ihnen vertraust: nach dem Einrichten in Codex /hooks öffnen und die Agentic-Hooks bestätigen. „Immer erlauben“ erlaubt bei Codex nur einmal, und bei Zeitüberschreitung lehnt Agentic ab, statt Codex hart abzubrechen.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
