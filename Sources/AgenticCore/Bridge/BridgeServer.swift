import Darwin
import Foundation
import Synchronization

/// Listens on the Unix socket in the app. Each connection carries one message;
/// for a request the connection stays open until `respond` or until the bridge hangs up.
public final class BridgeServer: Sendable {
    public struct Handlers: Sendable {
        public var onEvent: @Sendable (SessionEvent) -> Void
        public var onRequest: @Sendable (PermissionRequest) -> Void
        /// The bridge gave up (timeout, agent aborted) before an answer was sent.
        public var onWithdraw: @Sendable (UUID) -> Void

        public init(
            onEvent: @escaping @Sendable (SessionEvent) -> Void,
            onRequest: @escaping @Sendable (PermissionRequest) -> Void,
            onWithdraw: @escaping @Sendable (UUID) -> Void
        ) {
            self.onEvent = onEvent
            self.onRequest = onRequest
            self.onWithdraw = onWithdraw
        }
    }

    /// Seconds a fresh connection may take to send its message line.
    private static let messageTimeout: TimeInterval = 5

    public let socketPath: String
    private let handlers: Handlers
    private let listener: UnixSocket
    /// Connections of unanswered requests. Only the connection's own thread closes the socket.
    private let pending = Mutex<[UUID: UnixSocket]>([:])

    public init(socketPath: String = BridgeSocket.defaultPath, handlers: Handlers) throws {
        self.socketPath = socketPath
        self.handlers = handlers

        try FileManager.default.createDirectory(
            at: URL(filePath: socketPath).deletingLastPathComponent(), withIntermediateDirectories: true
        )
        // A live socket belongs to another instance; only a stale file may be replaced.
        if let existing = try? UnixSocket.connect(to: socketPath) {
            existing.close()
            throw BridgeError.alreadyRunning
        }
        unlink(socketPath)
        var address = try UnixSocket.makeAddress(socketPath)
        listener = try UnixSocket.open()
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(listener.fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bound == 0 else { throw BridgeError.system("bind", errno) }
        chmod(socketPath, 0o600)
        guard listen(listener.fd, 16) == 0 else { throw BridgeError.system("listen", errno) }

        let thread = Thread { [self] in acceptLoop() }
        thread.name = "BridgeServer.accept"
        thread.start()
    }

    /// Sends the answer to a waiting bridge. Unknown or withdrawn requests are ignored.
    public func respond(to requestID: UUID, with decision: PermissionDecision) {
        pending.withLock { pending in
            guard let socket = pending.removeValue(forKey: requestID) else { return }
            let response = PermissionResponse(requestID: requestID, decision: decision)
            try? socket.writeLine(BridgeCoding.encode(response))
            // Wakes the connection thread, which then closes the socket.
            socket.shutdown()
        }
    }

    /// Stops accepting connections and removes the socket file.
    public func stop() {
        listener.shutdown()
        listener.close()
        unlink(socketPath)
    }

    private func acceptLoop() {
        while true {
            let fd = accept(listener.fd, nil, nil)
            if fd < 0 {
                if errno == EINTR || errno == ECONNABORTED { continue }
                return
            }
            let connection = UnixSocket(fd: fd)
            Thread.detachNewThread { [self] in handle(connection) }
        }
    }

    private func handle(_ connection: UnixSocket) {
        defer { connection.close() }
        guard let line = try? connection.readLine(timeout: Self.messageTimeout),
              let message = try? BridgeCoding.decode(BridgeMessage.self, from: line)
        else { return }

        switch message {
        case .event(let event):
            handlers.onEvent(event)
        case .request(let request):
            pending.withLock { $0[request.id] = connection }
            handlers.onRequest(request)
            // Returns on hangup by the bridge or on shutdown after `respond`.
            while (try? connection.readLine(timeout: nil)) != nil {}
            let withdrawn = pending.withLock { $0.removeValue(forKey: request.id) != nil }
            if withdrawn {
                handlers.onWithdraw(request.id)
            }
        }
    }
}
