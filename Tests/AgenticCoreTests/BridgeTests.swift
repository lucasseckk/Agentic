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

    func limits(
        maximumMessageBytes: Int = 1024,
        maximumConnections: Int = 8,
        maximumPendingRequests: Int = 4,
        initialMessageTimeout: TimeInterval = 1,
        maximumRequestDuration: TimeInterval = 5
    ) -> BridgeLimits {
        BridgeLimits(
            maximumMessageBytes: maximumMessageBytes,
            maximumConnections: maximumConnections,
            maximumPendingRequests: maximumPendingRequests,
            initialMessageTimeout: initialMessageTimeout,
            maximumRequestDuration: maximumRequestDuration
        )
    }

    func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<200 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return condition()
    }

    /// Short path: Unix socket paths are limited to 104 bytes.
    func temporarySocketPath() -> String {
        "/tmp/agentic-test-\(UUID().uuidString.prefix(8)).sock"
    }

    func temporarySocketDirectory() throws -> URL {
        let directory = URL(filePath: "/tmp/agentic-test-\(UUID().uuidString.prefix(8))", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    @Test func productionLimitsLeaveRoomForHooks() {
        #expect(BridgeLimits.standard.maximumMessageBytes == 1024 * 1024)
        #expect(BridgeLimits.standard.maximumConnections == 64)
        #expect(BridgeLimits.standard.maximumPendingRequests == 32)
        #expect(BridgeLimits.standard.initialMessageTimeout == 5)
        #expect(BridgeLimits.standard.maximumRequestDuration > AgenticDefaults.requestTimeoutRange.upperBound)
    }

    @Test func acceptsExactMessageLimitAndRejectsTheNextByte() throws {
        var descriptors = [Int32](repeating: -1, count: 2)
        guard socketpair(AF_UNIX, SOCK_STREAM, 0, &descriptors) == 0 else {
            throw BridgeError.system("socketpair", errno)
        }
        let reader = UnixSocket(fd: descriptors[0])
        let writer = UnixSocket(fd: descriptors[1])
        defer {
            reader.close()
            writer.close()
        }

        let exact = Data(repeating: 0x61, count: 4)
        try writer.writeLine(exact)
        #expect(try reader.readLine(timeout: 1, maximumBytes: 4) == exact)

        try writer.writeLine(Data(repeating: 0x62, count: 5))
        #expect(throws: BridgeError.messageTooLarge(maximumBytes: 4)) {
            try reader.readLine(timeout: 1, maximumBytes: 4)
        }
    }

    @Test func closesIncompleteMessagesAfterTheDeadline() async throws {
        let path = temporarySocketPath()
        let server = try BridgeServer(
            socketPath: path,
            handlers: .init(onEvent: { _ in }, onRequest: { _ in }, onWithdraw: { _ in }),
            limits: limits(initialMessageTimeout: 0.1)
        )
        defer { server.stop() }

        let connection = try UnixSocket.connect(to: path)
        defer { connection.close() }
        #expect(await eventually { server.activeConnectionCount == 1 })
        let partial = Data("{\"type\":".utf8)
        _ = partial.withUnsafeBytes { Darwin.write(connection.fd, $0.baseAddress, $0.count) }

        #expect(await eventually { server.activeConnectionCount == 0 })
        #expect(throws: BridgeError.connectionClosed) {
            try connection.readLine(timeout: 1, maximumBytes: 1024)
        }
    }

    @Test func rejectsConnectionsOverTheLimitAndReleasesTheSlot() async throws {
        let path = temporarySocketPath()
        let server = try BridgeServer(
            socketPath: path,
            handlers: .init(onEvent: { _ in }, onRequest: { _ in }, onWithdraw: { _ in }),
            limits: limits(maximumConnections: 1)
        )
        defer { server.stop() }

        let first = try UnixSocket.connect(to: path)
        #expect(await eventually { server.activeConnectionCount == 1 })
        let rejected = try UnixSocket.connect(to: path)
        #expect(throws: BridgeError.connectionClosed) {
            try rejected.readLine(timeout: 1, maximumBytes: 1024)
        }
        rejected.close()

        first.close()
        #expect(await eventually { server.activeConnectionCount == 0 })
        let next = try UnixSocket.connect(to: path)
        #expect(await eventually { server.activeConnectionCount == 1 })
        next.close()
        #expect(await eventually { server.activeConnectionCount == 0 })
    }

    @Test func rejectsRequestsOverTheLimitAndReleasesTheSlot() async throws {
        let path = temporarySocketPath()
        let (requests, continuation) = AsyncStream.makeStream(of: PermissionRequest.self)
        let server = try BridgeServer(
            socketPath: path,
            handlers: .init(onEvent: { _ in }, onRequest: { continuation.yield($0) }, onWithdraw: { _ in }),
            limits: limits(maximumPendingRequests: 1)
        )
        defer { server.stop() }
        var iterator = requests.makeAsyncIterator()

        let firstRequest = PermissionRequest(session: session, title: "First")
        let first = Task.detached { try BridgeClient(socketPath: path).ask(firstRequest, timeout: 2) }
        #expect(await iterator.next()?.id == firstRequest.id)
        #expect(server.pendingRequestCount == 1)

        let rejected = PermissionRequest(session: session, title: "Rejected")
        #expect(throws: BridgeError.connectionClosed) {
            try BridgeClient(socketPath: path).ask(rejected, timeout: 1)
        }

        server.respond(to: firstRequest.id, with: .allow)
        #expect(try await first.value == .allow)
        #expect(await eventually { server.pendingRequestCount == 0 })

        let nextRequest = PermissionRequest(session: session, title: "Next")
        let next = Task.detached { try BridgeClient(socketPath: path).ask(nextRequest, timeout: 2) }
        #expect(await iterator.next()?.id == nextRequest.id)
        server.respond(to: nextRequest.id, with: .deny)
        #expect(try await next.value == .deny)
    }

    @Test func expiresRequestsAtTheServerDeadline() async throws {
        let path = temporarySocketPath()
        let (requests, requestContinuation) = AsyncStream.makeStream(of: PermissionRequest.self)
        let (withdrawals, withdrawalContinuation) = AsyncStream.makeStream(of: UUID.self)
        let server = try BridgeServer(
            socketPath: path,
            handlers: .init(
                onEvent: { _ in },
                onRequest: { requestContinuation.yield($0) },
                onWithdraw: { withdrawalContinuation.yield($0) }
            ),
            limits: limits(maximumPendingRequests: 1, maximumRequestDuration: 0.1)
        )
        defer { server.stop() }

        let request = PermissionRequest(session: session, title: "Bash")
        let answer = Task.detached { try BridgeClient(socketPath: path).ask(request, timeout: 2) }
        var requestIterator = requests.makeAsyncIterator()
        var withdrawalIterator = withdrawals.makeAsyncIterator()
        #expect(await requestIterator.next()?.id == request.id)
        #expect(await withdrawalIterator.next() == request.id)
        do {
            _ = try await answer.value
            Issue.record("server deadline should close the request")
        } catch {
            #expect(error as? BridgeError == .connectionClosed)
        }
        #expect(await eventually { server.pendingRequestCount == 0 && server.activeConnectionCount == 0 })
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
