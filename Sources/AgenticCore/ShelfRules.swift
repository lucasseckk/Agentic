import Foundation

/// Retention and filename rules for the temporary file shelf.
public enum ShelfRules {
    public static let lifetime: TimeInterval = 15 * 60

    public static func expirationDate(addedAt: Date) -> Date {
        addedAt.addingTimeInterval(lifetime)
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
