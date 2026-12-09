import Darwin
import Foundation

/// Atomically writes hook settings without exposing new files to other users.
public enum HookFileWriter {
    typealias PermissionSetter = (Int32, mode_t) -> Int32

    public static func write(
        _ data: Data,
        to url: URL,
        preservingExistingPermissions: Bool
    ) throws {
        try write(
            data,
            to: url,
            preservingExistingPermissions: preservingExistingPermissions,
            setPermissions: fchmod
        )
    }

    static func write(
        _ data: Data,
        to url: URL,
        preservingExistingPermissions: Bool,
        setPermissions: PermissionSetter
    ) throws {
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let permissions = preservingExistingPermissions ? try existingPermissions(at: url) ?? 0o600 : 0o600
        let temporary = directory.appending(path: ".\(url.lastPathComponent).\(UUID().uuidString).tmp")
        let descriptor = Darwin.open(temporary.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw posixError() }
        var descriptorIsOpen = true
        var renamed = false
        defer {
            if descriptorIsOpen { Darwin.close(descriptor) }
            if !renamed { unlink(temporary.path) }
        }

        guard setPermissions(descriptor, permissions) == 0 else { throw posixError() }
        try data.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let written = Darwin.write(descriptor, bytes.baseAddress! + offset, bytes.count - offset)
                if written < 0, errno == EINTR { continue }
                guard written > 0 else { throw posixError() }
                offset += written
            }
        }
        guard Darwin.close(descriptor) == 0 else {
            descriptorIsOpen = false
            throw posixError()
        }
        descriptorIsOpen = false
        guard rename(temporary.path, url.path) == 0 else { throw posixError() }
        renamed = true
    }

    private static func existingPermissions(at url: URL) throws -> mode_t? {
        var info = stat()
        if lstat(url.path, &info) == 0 {
            if info.st_mode & S_IFMT == S_IFLNK { return nil }
            guard info.st_mode & S_IFMT == S_IFREG else { throw CocoaError(.fileWriteInvalidFileName) }
            return info.st_mode & 0o7777
        }
        guard errno == ENOENT else { throw posixError() }
        return nil
    }

    private static func posixError() -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
}
