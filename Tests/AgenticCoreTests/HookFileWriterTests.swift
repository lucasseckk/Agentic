import Darwin
import Foundation
import Testing
@testable import AgenticCore

struct HookFileWriterTests {
    func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "agentic-hook-files-\(UUID())")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func permissions(of url: URL) throws -> Int {
        let value = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? NSNumber
        return try #require(value).intValue
    }

    @Test func newSettingsArePrivate() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let settings = directory.appending(path: "settings.json")

        try HookFileWriter.write(Data("new".utf8), to: settings, preservingExistingPermissions: true)

        #expect(try Data(contentsOf: settings) == Data("new".utf8))
        #expect(try permissions(of: settings) == 0o600)
    }

    @Test func existingSettingsKeepTheirPermissions() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let settings = directory.appending(path: "settings.json")
        try Data("old".utf8).write(to: settings)
        try FileManager.default.setAttributes([.posixPermissions: 0o640], ofItemAtPath: settings.path)

        try HookFileWriter.write(Data("new".utf8), to: settings, preservingExistingPermissions: true)

        #expect(try Data(contentsOf: settings) == Data("new".utf8))
        #expect(try permissions(of: settings) == 0o640)
    }

    @Test func backupsAreAlwaysPrivate() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let backup = directory.appending(path: "settings.json.agentic-backup")

        try HookFileWriter.write(Data("backup".utf8), to: backup, preservingExistingPermissions: false)

        #expect(try permissions(of: backup) == 0o600)
    }

    @Test func replacesSymlinksWithoutFollowingThem() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let target = directory.appending(path: "target.json")
        let settings = directory.appending(path: "settings.json")
        try Data("target".utf8).write(to: target)
        try FileManager.default.createSymbolicLink(at: settings, withDestinationURL: target)

        try HookFileWriter.write(Data("settings".utf8), to: settings, preservingExistingPermissions: true)

        #expect(try Data(contentsOf: target) == Data("target".utf8))
        #expect(try Data(contentsOf: settings) == Data("settings".utf8))
        #expect(try permissions(of: settings) == 0o600)
    }

    @Test func permissionErrorsLeaveTheOriginalUntouched() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let settings = directory.appending(path: "settings.json")
        try Data("old".utf8).write(to: settings)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: settings.path)

        #expect(throws: POSIXError(.EACCES)) {
            try HookFileWriter.write(
                Data("new".utf8),
                to: settings,
                preservingExistingPermissions: true
            ) { _, _ in
                errno = EACCES
                return -1
            }
        }
        #expect(try Data(contentsOf: settings) == Data("old".utf8))
        #expect(try permissions(of: settings) == 0o600)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path) == ["settings.json"])
    }
}
