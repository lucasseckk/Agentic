import AgenticCore
import Foundation
import Observation

/// Installs Agentic's hooks into an agent's hook file after the user saw a preview.
/// Every write is preceded by a timestamped backup next to the file.
@MainActor
@Observable
final class HookSetup {
    let dialect: HookDialect
    let settingsURL: URL
    private(set) var isInstalled = false
    /// Installed by an older Agentic or for another bridge path.
    private(set) var needsUpdate = false
    /// Outdated in a way maintenance may fix on its own (see `HookInstaller.needsAutomaticUpdate`).
    private(set) var needsAutomaticUpdate = false
    private(set) var lastBackupURL: URL?
    private(set) var errorMessage: String?

    /// The bridge next to the app's executable (inside Agentic.app or the build directory).
    var bridgePath: String {
        Bundle.main.executableURL!.deletingLastPathComponent().appending(path: "agentic-bridge").path
    }

    init(dialect: HookDialect) {
        self.dialect = dialect
        let home = FileManager.default.homeDirectoryForCurrentUser
        settingsURL = switch dialect {
        case .claude: home.appending(path: ".claude/settings.json")
        case .codex: home.appending(path: ".codex/hooks.json")
        }
        refresh()
    }

    func refresh() {
        let settings = currentSettings()
        isInstalled = HookInstaller.isInstalled(in: settings, dialect: dialect)
        needsUpdate = HookInstaller.needsUpdate(in: settings, bridgePath: bridgePath, dialect: dialect)
        needsAutomaticUpdate = HookInstaller.needsAutomaticUpdate(
            in: settings, bridgePath: bridgePath, dialect: dialect, fileExists: FileManager.default.fileExists(atPath:)
        )
    }

    /// The settings file as it would look after installing, for the preview.
    func previewInstall() -> String {
        preview { try HookInstaller.install(into: $0, bridgePath: bridgePath, dialect: dialect) }
    }

    func previewUninstall() -> String {
        preview { try HookInstaller.uninstall(from: $0, dialect: dialect) }
    }

    func install() {
        write { try HookInstaller.install(into: $0, bridgePath: bridgePath, dialect: dialect) }
    }

    func uninstall() {
        write { try HookInstaller.uninstall(from: $0, dialect: dialect) }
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
                let backup = settingsURL.deletingLastPathComponent().appending(path: "\(settingsURL.lastPathComponent).agentic-backup-\(stamp)")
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
