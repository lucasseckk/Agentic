import Darwin
import Foundation
import Synchronization
import Testing
@testable import AgenticCore

struct BridgeCodingTests {
    let session = SessionInfo(agent: "claude", sessionID: "s1", cwd: "/Users/me/Developer/Agentic")

    @Test(arguments: [
        PermissionDecision.allow, .deny, .allowAlways, .denyWithReason("Bitte nicht pushen"), .choose(2),
    ])
    func decisionRoundTrip(decision: PermissionDecision) throws {
        let data = try BridgeCoding.encode(decision)
        #expect(try BridgeCoding.decode(PermissionDecision.self, from: data) == decision)
    }

    @Test func messageRoundTrip() throws {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let messages: [BridgeMessage] = [
            .event(SessionEvent(session: session, kind: .toolStarted, detail: "Bash", date: date)),
            .request(PermissionRequest(session: session, title: "Bash", detail: "git push", options: ["A", "B"], date: date)),
        ]
        for message in messages {
            let data = try BridgeCoding.encode(message)
            #expect(!data.contains(0x0A), "a message must fit on one line")
            #expect(try BridgeCoding.decode(BridgeMessage.self, from: data) == message)
        }
    }

    @Test func ttyIsOptional() throws {
        let withTTY = SessionInfo(agent: "claude", sessionID: "s", cwd: "/", tty: "/dev/ttys003")
        #expect(try BridgeCoding.decode(SessionInfo.self, from: BridgeCoding.encode(withTTY)) == withTTY)
        let old = try BridgeCoding.decode(SessionInfo.self, from: Data(#"{"agent":"claude","sessionID":"s","cwd":"/"}"#.utf8))
        #expect(old.tty == nil)
    }

    @Test func decodesDocumentedRequest() throws {
        let json = """
            {"type":"request","request":{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","session":{"agent":"my-agent","sessionID":"42","cwd":"/tmp"},"title":"Deploy","options":[],"date":"2026-10-31T18:00:00Z"}}
            """
        guard case .request(let request) = try BridgeCoding.decode(BridgeMessage.self, from: Data(json.utf8)) else {
            Issue.record("expected a request")
            return
        }
        #expect(request.session.agent == "my-agent")
        #expect(request.detail == nil)
    }

    @Test func rejectsResponseForAnotherRequest() throws {
        let expected = UUID()
        let actual = UUID()
        let response = PermissionResponse(requestID: actual, decision: .allow)
        #expect(throws: BridgeError.responseIDMismatch(expected: expected, actual: actual)) {
            try response.decision(matching: expected)
        }
    }
}

/// Runs real sockets in a temporary directory; serialized because each test starts a server.
@Suite(.serialized)
struct BridgeSocketTests {
    let session = SessionInfo(agent: "codex", sessionID: "s2", cwd: "/tmp")

    /// Short path: Unix socket paths are limited to 104 bytes.
    func temporarySocketPath() -> String {
        "/tmp/agentic-test-\(UUID().uuidString.prefix(8)).sock"
    }

    func temporarySocketDirectory() throws -> URL {
        let directory = URL(filePath: "/tmp/agentic-test-\(UUID().uuidString.prefix(8))", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    @Test func secondServerOnLiveSocketFails() throws {
        let path = temporarySocketPath()
        let handlers = BridgeServer.Handlers(onEvent: { _ in }, onRequest: { _ in }, onWithdraw: { _ in })
        let first = try BridgeServer(socketPath: path, handlers: handlers)
        defer { first.stop() }
        #expect(throws: BridgeError.alreadyRunning) {
            try BridgeServer(socketPath: path, handlers: handlers)
        }
    }

    @Test func reportsAppNotRunning() {
        let client = BridgeClient(socketPath: temporarySocketPath())
        #expect(throws: BridgeError.appNotRunning) {
            try client.send(SessionEvent(session: session, kind: .started))
        }
    }

    @Test func deliversEvents() async throws {
        let path = temporarySocketPath()
        let (events, continuation) = AsyncStream.makeStream(of: SessionEvent.self)
        let server = try BridgeServer(socketPath: path, handlers: .init(
            onEvent: { continuation.yield($0) }, onRequest: { _ in }, onWithdraw: { _ in }
        ))
        defer { server.stop() }

        let event = SessionEvent(session: session, kind: .promptSubmitted, date: Date(timeIntervalSince1970: 0))
        try BridgeClient(socketPath: path).send(event)
        var iterator = events.makeAsyncIterator()
        #expect(await iterator.next() == event)
    }

    @Test func answersRequests() throws {
        let path = temporarySocketPath()
        let serverBox = Mutex<BridgeServer?>(nil)
        let server = try BridgeServer(socketPath: path, handlers: .init(
            onEvent: { _ in },
            onRequest: { request in serverBox.withLock { $0?.respond(to: request.id, with: .denyWithReason("nein")) } },
            onWithdraw: { _ in }
        ))
        serverBox.withLock { $0 = server }
        defer { server.stop() }

        let request = PermissionRequest(session: session, title: "Bash", detail: "rm -rf build")
        let decision = try BridgeClient(socketPath: path).ask(request, timeout: 5)
        #expect(decision == .denyWithReason("nein"))
    }

    @Test func timeoutWithdrawsRequest() async throws {
        let path = temporarySocketPath()
        let (withdrawn, continuation) = AsyncStream.makeStream(of: UUID.self)
        let server = try BridgeServer(socketPath: path, handlers: .init(
            onEvent: { _ in }, onRequest: { _ in }, onWithdraw: { continuation.yield($0) }
        ))
        defer { server.stop() }

        let request = PermissionRequest(session: session, title: "Bash")
        #expect(throws: BridgeError.timedOut) {
            try BridgeClient(socketPath: path).ask(request, timeout: 0.2)
        }
        var iterator = withdrawn.makeAsyncIterator()
        #expect(await iterator.next() == request.id)

        // A late answer to a withdrawn request is ignored.
        server.respond(to: request.id, with: .allow)
    }

    @Test func appliesPrivateDirectoryAndSocketPermissions() throws {
        let directory = try temporarySocketDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let path = directory.appending(path: "bridge.sock").path
        let handlers = BridgeServer.Handlers(onEvent: { _ in }, onRequest: { _ in }, onWithdraw: { _ in })
        let server = try BridgeServer(socketPath: path, handlers: handlers)
        defer { server.stop() }

        let directoryMode = try FileManager.default.attributesOfItem(atPath: directory.path)[.posixPermissions] as? NSNumber
        let socketMode = try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? NSNumber
        #expect(directoryMode?.intValue == 0o700)
        #expect(socketMode?.intValue == 0o600)
    }

    @Test func failsWhenSocketPermissionsCannotBeSet() throws {
        let directory = try temporarySocketDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let path = directory.appending(path: "bridge.sock").path
        let handlers = BridgeServer.Handlers(onEvent: { _ in }, onRequest: { _ in }, onWithdraw: { _ in })
        var calls = 0

        #expect(throws: BridgeError.system("chmod", EACCES)) {
            try BridgeServer(socketPath: path, handlers: handlers) { _, _ in
                calls += 1
                if calls == 1 { return chmod(directory.path, 0o700) }
                errno = EACCES
                return -1
            }
        }
        #expect(!FileManager.default.fileExists(atPath: path))
    }

    @Test func rejectsDuplicateActiveRequestIDs() async throws {
        let path = temporarySocketPath()
        let (requests, continuation) = AsyncStream.makeStream(of: PermissionRequest.self)
        let server = try BridgeServer(socketPath: path, handlers: .init(
            onEvent: { _ in }, onRequest: { continuation.yield($0) }, onWithdraw: { _ in }
        ))
        defer { server.stop() }
        let request = PermissionRequest(id: UUID(), session: session, title: "Bash")
        let first = Task.detached { try BridgeClient(socketPath: path).ask(request, timeout: 5) }
        var iterator = requests.makeAsyncIterator()
        _ = await iterator.next()

        #expect(throws: BridgeError.connectionClosed) {
            try BridgeClient(socketPath: path).ask(request, timeout: 1)
        }
        server.respond(to: request.id, with: .allow)
        #expect(try await first.value == .allow)
    }
}
