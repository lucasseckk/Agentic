import AgenticCore
import AppKit
import Foundation
import Observation
import UniformTypeIdentifiers

struct ClipboardEntry: Identifiable {
    enum Content {
        case text(String)
        case url(URL)
        case image(Data)
    }

    let id = UUID()
    let content: Content
    let copiedAt: Date

    var title: String {
        switch content {
        case let .text(text): text
        case let .url(url): url.absoluteString
        case .image: "Bild"
        }
    }

    var fingerprint: String {
        switch content {
        case let .text(text): "text:\(text)"
        case let .url(url): "url:\(url.absoluteString)"
        case let .image(data): "image:\(data.hashValue)"
        }
    }
}

struct ShelfFile: Identifiable {
    let url: URL
    let addedAt: Date

    var id: URL { url }
    var name: String { url.lastPathComponent }
    var expiresAt: Date { ShelfRules.expirationDate(addedAt: addedAt) }
}

/// Keeps recent clipboard entries in memory and files in a short-lived cache.
@MainActor
@Observable
final class ShelfService: NSObject {
    private(set) var clipboardEntries: [ClipboardEntry] = []
    private(set) var files: [ShelfFile] = []
    private(set) var confirmedClipboardID: UUID?
    private(set) var message: String?

    @ObservationIgnored private let pasteboard = NSPasteboard.general
    @ObservationIgnored private var lastChangeCount: Int
    @ObservationIgnored private var clipboardTimer: Timer?
    @ObservationIgnored private var cleanupTimer: Timer?
    @ObservationIgnored private let shelfDirectory: URL

    override init() {
        lastChangeCount = pasteboard.changeCount
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        shelfDirectory = caches
            .appending(path: Bundle.main.bundleIdentifier ?? "Agentic", directoryHint: .isDirectory)
            .appending(path: "Shelf", directoryHint: .isDirectory)
        super.init()
        try? FileManager.default.createDirectory(at: shelfDirectory, withIntermediateDirectories: true)
        reloadFiles()
        removeExpiredFiles()
        reloadFiles()
        clipboardTimer = Timer.scheduledTimer(
            timeInterval: 1,
            target: self,
            selector: #selector(checkPasteboard),
            userInfo: nil,
            repeats: true
        )
        cleanupTimer = Timer.scheduledTimer(
            timeInterval: 10,
            target: self,
            selector: #selector(cleanupFiles),
            userInfo: nil,
            repeats: true
        )
        // Let macOS bundle the wake-ups with others instead of waking just for these (#86).
        clipboardTimer?.tolerance = 0.3
        cleanupTimer?.tolerance = 3
    }

    func copyAgain(_ entry: ClipboardEntry) {
        pasteboard.clearContents()
        switch entry.content {
        case let .text(text):
            pasteboard.setString(text, forType: .string)
        case let .url(url):
            pasteboard.writeObjects([url as NSURL])
        case let .image(data):
            if let image = NSImage(data: data) {
                pasteboard.writeObjects([image])
            }
        }
        lastChangeCount = pasteboard.changeCount
        confirmedClipboardID = entry.id
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            if self?.confirmedClipboardID == entry.id {
                self?.confirmedClipboardID = nil
            }
        }
    }

    func reveal(_ file: ShelfFile) {
        NSWorkspace.shared.activateFileViewerSelecting([file.url])
    }

    func importProviders(_ providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            importProvider(provider)
        }
        return !providers.isEmpty
    }

    @objc nonisolated private func checkPasteboard() {
        Task { @MainActor [weak self] in self?.recordPasteboardChange() }
    }

    @objc nonisolated private func cleanupFiles() {
        Task { @MainActor [weak self] in self?.removeExpiredFiles() }
    }

    private func recordPasteboardChange() {
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        let sensitiveTypes = [
            NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"),
            NSPasteboard.PasteboardType("org.nspasteboard.TransientType"),
        ]
        guard pasteboard.availableType(from: sensitiveTypes) == nil, let content = clipboardContent() else { return }
        let entry = ClipboardEntry(content: content, copiedAt: Date())
        clipboardEntries.removeAll { $0.fingerprint == entry.fingerprint }
        clipboardEntries.insert(entry, at: 0)
        clipboardEntries = Array(clipboardEntries.prefix(10))
    }

    private func clipboardContent() -> ClipboardEntry.Content? {
        if let url = pasteboard.readObjects(forClasses: [NSURL.self])?.first as? URL {
            return .url(url)
        }
        // PNG instead of TIFF: a copied screenshot would otherwise keep ~20 MB per entry in memory.
        if let image = NSImage(pasteboard: pasteboard), let tiff = image.tiffRepresentation,
           let data = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            return .image(data)
        }
        return pasteboard.string(forType: .string).map(ClipboardEntry.Content.text)
    }

    private func importProvider(_ provider: NSItemProvider) {
        let directory = shelfDirectory
        let preferredName = provider.suggestedName
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { [weak self] item, _ in
                guard let url = Self.url(from: item) else { return }
                self?.importURL(url, preferredName: preferredName, directory: directory)
            }
            return
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { [weak self] item, _ in
                guard let url = Self.url(from: item) else { return }
                self?.importURL(url, preferredName: preferredName, directory: directory)
            }
            return
        }
        guard let type = provider.registeredContentTypes.first(where: { $0.conforms(to: .data) }) else { return }
        _ = provider.loadFileRepresentation(for: type, openInPlace: false) { [weak self] temporaryURL, _, _ in
            guard let temporaryURL else { return }
            do {
                try Self.copyIntoShelf(temporaryURL, directory: directory, preferredName: preferredName)
                Task { @MainActor [weak self] in
                    self?.message = nil
                    self?.reloadFiles()
                }
            } catch {
                let message = (error as? ShelfError)?.message ?? "Datei konnte nicht abgelegt werden."
                Task { @MainActor [weak self] in self?.message = message }
            }
        }
    }

    private nonisolated func importURL(_ url: URL, preferredName: String?, directory: URL) {
        if url.isFileURL {
            do {
                try Self.copyIntoShelf(url, directory: directory, preferredName: preferredName)
                Task { @MainActor [weak self] in
                    self?.message = nil
                    self?.reloadFiles()
                }
            } catch {
                let message = (error as? ShelfError)?.message ?? "Datei konnte nicht abgelegt werden."
                Task { @MainActor [weak self] in self?.message = message }
            }
        } else if url.scheme == "http" || url.scheme == "https" {
            Task { [weak self] in
                do {
                    let (temporaryURL, response) = try await LimitedDownload.start(url, limit: ShelfRules.maxSize)
                    defer { try? FileManager.default.removeItem(at: temporaryURL) }
                    try Self.copyIntoShelf(
                        temporaryURL,
                        directory: directory,
                        preferredName: response.suggestedFilename ?? preferredName ?? url.lastPathComponent
                    )
                    await MainActor.run {
                        self?.message = nil
                        self?.reloadFiles()
                    }
                } catch ShelfError.tooLarge {
                    await MainActor.run { self?.message = ShelfError.tooLarge.message }
                } catch {
                    await MainActor.run { self?.message = "Download konnte nicht abgelegt werden." }
                }
            }
        }
    }

    private nonisolated static func copyIntoShelf(
        _ source: URL,
        directory: URL,
        preferredName: String?
    ) throws {
        let fileManager = FileManager.default
        // Checked again after a download, since servers may announce a wrong length (#84).
        guard Self.size(of: source) <= ShelfRules.maxSize else { throw ShelfError.tooLarge }
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        // Names from outside are reduced to one plain filename, and the result is checked
        // once more, so nothing lands outside the shelf (#85).
        let name = ShelfRules.safeFilename(preferredName?.isEmpty == false ? preferredName : source.lastPathComponent)
        let existing = Set((try? fileManager.contentsOfDirectory(atPath: directory.path)) ?? [])
        let destination = directory.appending(path: ShelfRules.uniqueFilename(name, existingNames: existing))
        guard ShelfRules.isDirectChild(destination, of: directory) else { throw CocoaError(.fileWriteInvalidFileName) }
        try fileManager.copyItem(at: source, to: destination)
        let now = Date()
        try fileManager.setAttributes([.creationDate: now, .modificationDate: now], ofItemAtPath: destination.path)
    }

    private func reloadFiles() {
        let keys: Set<URLResourceKey> = [.creationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: shelfDirectory,
            includingPropertiesForKeys: Array(keys),
            options: .skipsHiddenFiles
        )) ?? []
        files = urls.compactMap { url in
            let addedAt = try? url.resourceValues(forKeys: keys).creationDate
            return ShelfFile(url: url, addedAt: addedAt ?? Date())
        }
        .sorted { $0.addedAt > $1.addedAt }
    }

    private func removeExpiredFiles() {
        let now = Date()
        for file in files where file.expiresAt <= now {
            try? FileManager.default.removeItem(at: file.url)
        }
        // Only touch the observed list when something expired, so views are not redrawn for nothing.
        if files.contains(where: { $0.expiresAt <= now }) {
            files.removeAll { $0.expiresAt <= now }
        }
    }

    /// Size of a file, or of all files in a folder.
    private nonisolated static func size(of url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .totalFileAllocatedSizeKey, .fileSizeKey]
        let values = try? url.resourceValues(forKeys: keys)
        guard values?.isDirectory == true else {
            return Int64(values?.fileSize ?? values?.totalFileAllocatedSize ?? 0)
        }
        var total: Int64 = 0
        let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys))
        while let file = enumerator?.nextObject() as? URL {
            total += Int64((try? file.resourceValues(forKeys: keys))?.fileSize ?? 0)
            if total > ShelfRules.maxSize { break }
        }
        return total
    }

    private nonisolated static func url(from item: NSSecureCoding?) -> URL? {
        if let url = item as? URL { return url }
        if let data = item as? Data {
            return URL(dataRepresentation: data, relativeTo: nil)
        }
        if let string = item as? String { return URL(string: string) }
        return nil
    }
}
