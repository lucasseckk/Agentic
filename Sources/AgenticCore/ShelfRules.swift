import Foundation

/// Retention and filename rules for the temporary file shelf.
public enum ShelfRules {
    public static let lifetime: TimeInterval = 15 * 60

    public static func expirationDate(addedAt: Date) -> Date {
        addedAt.addingTimeInterval(lifetime)
    }

    /// Largest file or folder the shelf takes, local or downloaded (#84). The shelf is a short
    /// stop for handing things on, not storage; 500 MB covers screen recordings and archives.
    public static let maxSize: Int64 = 500 * 1024 * 1024

    /// True if a download must stop: the announced length or the bytes received so far are
    /// over the limit. Servers may announce no length (-1) or a wrong one.
    public static func exceedsLimit(expectedBytes: Int64?, receivedBytes: Int64, limit: Int64 = maxSize) -> Bool {
        if let expectedBytes, expectedBytes > limit { return true }
        return receivedBytes > limit
    }

    /// Name for files without a usable name of their own.
    public static let fallbackFilename = "Datei"

    /// Reduces a name from outside (drag source, HTTP header) to a single plain filename, so
    /// it cannot leave the shelf directory (#85): only the last path component counts, both
    /// `/` and `\` separate, control characters and `:` go, and leading dots are dropped, as
    /// hidden files would never expire. Overlong names are shortened, keeping the extension.
    public static func safeFilename(_ name: String?) -> String {
        let lastComponent = (name ?? "")
            .split(whereSeparator: { $0 == "/" || $0 == "\\" })
            .last.map(String.init) ?? ""
        var cleaned = String(lastComponent.unicodeScalars.filter { scalar in
            !CharacterSet.controlCharacters.contains(scalar) && scalar != ":"
        })
        .trimmingCharacters(in: .whitespaces)
        while cleaned.hasPrefix(".") { cleaned.removeFirst() }
        guard !cleaned.isEmpty else { return fallbackFilename }
        let maxBytes = 200
        guard cleaned.utf8.count > maxBytes else { return cleaned }
        let pathExtension = (cleaned as NSString).pathExtension
        let suffix = pathExtension.isEmpty || pathExtension.utf8.count > 20 ? "" : "." + pathExtension
        var base = suffix.isEmpty ? cleaned : String(cleaned.dropLast(suffix.count))
        while base.utf8.count + suffix.utf8.count > maxBytes { base.removeLast() }
        return base + suffix
    }

    /// True if `file` lies directly in `directory`, after resolving `..` and symlinks.
    public static func isDirectChild(_ file: URL, of directory: URL) -> Bool {
        let parent = file.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath()
        return parent.path == directory.standardizedFileURL.resolvingSymlinksInPath().path
            && !["", ".", ".."].contains(file.lastPathComponent)
    }

    public static func uniqueFilename(_ preferredName: String, existingNames: Set<String>) -> String {
        guard existingNames.contains(preferredName) else { return preferredName }
        let url = URL(fileURLWithPath: preferredName)
        let base = url.deletingPathExtension().lastPathComponent
        let extensionSuffix = url.pathExtension.isEmpty ? "" : ".\(url.pathExtension)"
        var number = 2
        while existingNames.contains("\(base) \(number)\(extensionSuffix)") {
            number += 1
        }
        return "\(base) \(number)\(extensionSuffix)"
    }
}
