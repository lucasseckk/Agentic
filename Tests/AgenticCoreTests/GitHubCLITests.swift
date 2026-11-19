import AgenticCore
import Foundation
import Testing

struct GitHubCLITests {
    @Test func prefersAppleSiliconHomebrew() {
        #expect(GitHubCLI.path { _ in true } == "/opt/homebrew/bin/gh")
    }

    @Test func fallsBackToIntelHomebrew() {
        #expect(GitHubCLI.path { $0 == "/usr/local/bin/gh" } == "/usr/local/bin/gh")
    }

    @Test func neverFallsBackToPath() {
        #expect(GitHubCLI.path { _ in false } == nil)
        #expect(GitHubCLI.candidatePaths.allSatisfy { $0.hasPrefix("/") })
    }

    @Test func trustsOnlyRootOrOwnFilesWithoutForeignWriteAccess() {
        #expect(GitHubCLI.isTrusted(owner: 0, permissions: 0o755, currentUser: 501))
        #expect(GitHubCLI.isTrusted(owner: 501, permissions: 0o555, currentUser: 501))
        #expect(!GitHubCLI.isTrusted(owner: 502, permissions: 0o755, currentUser: 501))
        #expect(!GitHubCLI.isTrusted(owner: 501, permissions: 0o775, currentUser: 501))
        #expect(!GitHubCLI.isTrusted(owner: 0, permissions: 0o757, currentUser: 501))
    }

    @Test func checksTheFileBehindALink() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let binary = directory.appending(path: "gh")
        let link = directory.appending(path: "link")
        try Data("#!/bin/sh\n".utf8).write(to: binary)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: binary)

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)
        #expect(GitHubCLI.isTrustedExecutable(atPath: link.path))
        try FileManager.default.setAttributes([.posixPermissions: 0o777], ofItemAtPath: binary.path)
        #expect(!GitHubCLI.isTrustedExecutable(atPath: link.path))
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: binary.path)
        #expect(!GitHubCLI.isTrustedExecutable(atPath: link.path))
        #expect(!GitHubCLI.isTrustedExecutable(atPath: directory.path))
    }
}
