import AgenticCore
import Foundation
import Observation

/// Installs Agentic's hooks into `~/.claude/settings.json` after the user saw a preview.
/// Every write is preceded by a timestamped backup next to the file.
@MainActor
@Observable
final class ClaudeHookSetup {
    let settingsURL = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/settings.json")
    private(set) var isInstalled = false
    private(set) var lastBackupURL: URL?
    private(set) var errorMessage: String?

    /// The bridge next to the app's executable (inside Agentic.app or the build directory).
    var bridgePath: String {
        Bundle.main.executableURL!.deletingLastPathComponent().appending(path: "agentic-bridge").path
    }

    init() {
        refresh()
    }

    func refresh() {
        isInstalled = ClaudeHookInstaller.isInstalled(in: currentSettings())
    }

    /// The settings file as it would look after installing, for the preview.
    func previewInstall() -> String {
        preview { try ClaudeHookInstaller.install(into: $0, bridgePath: bridgePath) }
    }

    func previewUninstall() -> String {
        preview { try ClaudeHookInstaller.uninstall(from: $0) }
    }

    func install() {
        write { try ClaudeHookInstaller.install(into: $0, bridgePath: bridgePath) }
    }

    func uninstall() {
        write { try ClaudeHookInstaller.uninstall(from: $0) }
    }

    private func currentSettings() -> Data? {
        try? Data(contentsOf: settingsURL)
    }

    private func preview(_ transform: (Data?) throws -> Data) -> String {
        do {
            return String(decoding: try transform(currentSettings()), as: UTF8.self)
        } catch {
            return "settings.json kann nicht gelesen werden: \(error.localizedDescription)"
        }
    }

    private func write(_ transform: (Data?) throws -> Data) {
        errorMessage = nil
        do {
            let current = currentSettings()
            let updated = try transform(current)
            if let current {
                let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false).timeSeparator(.omitted))
                let backup = settingsURL.deletingLastPathComponent().appending(path: "settings.json.agentic-backup-\(stamp)")
                try current.write(to: backup)
                lastBackupURL = backup
            }
            try FileManager.default.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try updated.write(to: settingsURL, options: .atomic)
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }
}
