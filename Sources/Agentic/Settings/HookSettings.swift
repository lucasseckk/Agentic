import AgenticCore
import SwiftUI

/// Hook status and setup for Claude Code or Codex in one row, with a preview before writing.
struct HookRow: View {
    @State private var setup: HookSetup
    @State private var pendingChange: PendingChange?

    init(dialect: HookDialect) {
        _setup = State(initialValue: HookSetup(dialect: dialect))
    }

    private enum PendingChange: Identifiable {
        case install, uninstall
        var id: Self { self }
    }

    private var status: some View {
        let (text, color): (String, Color) = setup.needsUpdate
            ? ("veraltet", .orange) : setup.isInstalled ? ("aktiv", .green) : ("aus", .secondary)
        return HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).foregroundStyle(.secondary)
        }
        .help(setup.lastBackupURL.map { "Backup: \($0.path)" } ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent {
                HStack(spacing: 8) {
                    status
                    Button(setup.isInstalled ? "Aktualisieren …" : "Einrichten …") { pendingChange = .install }
                    if setup.isInstalled {
                        Menu {
                            Button("Hooks entfernen …", role: .destructive) { pendingChange = .uninstall }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                }
            } label: {
                Label(setup.dialect == .claude ? "Claude Code" : "Codex", systemImage: "link")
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
            Text("So sieht \(fileURL.path) danach aus. Vorher wird ein Backup angelegt.")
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
