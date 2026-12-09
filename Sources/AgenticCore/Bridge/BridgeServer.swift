import Darwin
import Foundation
import Synchronization

/// Resource limits for the local bridge protocol.
struct BridgeLimits: Sendable {
    static let standard = BridgeLimits(
        maximumMessageBytes: 1024 * 1024,
        maximumConnections: 64,
        maximumPendingRequests: 32,
        initialMessageTimeout: 5,
        maximumRequestDuration: AgenticDefaults.requestTimeoutRange.upperBound + 30
    )

    let maximumMessageBytes: Int
    let maximumConnections: Int
    let maximumPendingRequests: Int
    let initialMessageTimeout: TimeInterval
    let maximumRequestDuration: TimeInterval
}

/// Listens on the Unix socket in the app. Each connection carries one message;
/// for a request the connection stays open until `respond` or until the bridge hangs up.
public final class BridgeServer: Sendable {
    typealias PermissionSetter = (String, mode_t) -> Int32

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

    public let socketPath: String
    private let handlers: Handlers
    private let limits: BridgeLimits
    private let listener: UnixSocket
    private let activeConnections = Mutex(0)
    /// Connections of unanswered requests. Only the connection's own thread closes the socket.
    private let pending = Mutex<[UUID: UnixSocket]>([:])

    public convenience init(socketPath: String = BridgeSocket.defaultPath, handlers: Handlers) throws {
        try self.init(socketPath: socketPath, handlers: handlers, limits: .standard) { path, mode in
            chmod(path, mode)
        }
    }

    convenience init(socketPath: String, handlers: Handlers, limits: BridgeLimits) throws {
        try self.init(socketPath: socketPath, handlers: handlers, limits: limits) { path, mode in
            chmod(path, mode)
        }
    }

    init(
        socketPath: String, handlers: Handlers, limits: BridgeLimits = .standard,
        setPermissions: PermissionSetter
    ) throws {
        self.socketPath = socketPath
        self.handlers = handlers
        self.limits = limits

        let directory = URL(filePath: socketPath).deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true
        )
        try Self.secureDirectory(at: directory.path, setPermissions: setPermissions)
        // A live socket belongs to another instance; only a stale file may be replaced.
        if let existing = try? UnixSocket.connect(to: socketPath) {
            existing.close()
            throw BridgeError.alreadyRunning
        }
        unlink(socketPath)
        var address = try UnixSocket.makeAddress(socketPath)
        let newListener = try UnixSocket.open()
        do {
            let bound = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    bind(newListener.fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
                }
            }
            guard bound == 0 else { throw BridgeError.system("bind", errno) }
            guard setPermissions(socketPath, 0o600) == 0 else { throw BridgeError.system("chmod", errno) }
            guard try Self.fileMode(at: socketPath).permissions == 0o600 else {
                throw BridgeError.insecurePermissions(socketPath)
            }
            guard listen(newListener.fd, 16) == 0 else { throw BridgeError.system("listen", errno) }
        } catch {
            newListener.close()
            unlink(socketPath)
            throw error
        }
        listener = newListener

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
            let admitted = activeConnections.withLock { count in
                guard count < limits.maximumConnections else { return false }
                count += 1
                return true
            }
            guard admitted else {
                connection.close()
                continue
            }
            Thread.detachNewThread { [self] in handle(connection) }
        }
    }

    private func handle(_ connection: UnixSocket) {
        defer {
            connection.close()
            activeConnections.withLock { $0 -= 1 }
        }
        guard let line = try? connection.readLine(
            timeout: limits.initialMessageTimeout, maximumBytes: limits.maximumMessageBytes
        ),
              let message = try? BridgeCoding.decode(BridgeMessage.self, from: line)
        else { return }

        switch message {
        case .event(let event):
            handlers.onEvent(event)
        case .request(let request):
            let inserted = pending.withLock { pending in
                guard pending.count < limits.maximumPendingRequests, pending[request.id] == nil else { return false }
                pending[request.id] = connection
                return true
            }
            guard inserted else { return }
            handlers.onRequest(request)
            // Returns on hangup, shutdown after `respond`, unexpected input or the server deadline.
            _ = try? connection.readLine(
                timeout: limits.maximumRequestDuration, maximumBytes: limits.maximumMessageBytes
            )
            let withdrawn = pending.withLock { $0.removeValue(forKey: request.id) != nil }
            if withdrawn {
                handlers.onWithdraw(request.id)
            }
        }
    }

    var activeConnectionCount: Int { activeConnections.withLock { $0 } }
    var pendingRequestCount: Int { pending.withLock { $0.count } }

    private static func secureDirectory(at path: String, setPermissions: PermissionSetter) throws {
        var mode = try fileMode(at: path)
        if mode.owner == geteuid() {
            guard setPermissions(path, 0o700) == 0 else { throw BridgeError.system("chmod", errno) }
            mode = try fileMode(at: path)
            guard mode.permissions == 0o700 else { throw BridgeError.insecurePermissions(path) }
            return
        }
        let writableByOthers = mode.permissions & 0o022 != 0
        let isSticky = mode.permissions & 0o1000 != 0
        guard !writableByOthers || isSticky else { throw BridgeError.insecurePermissions(path) }
    }

    private static func fileMode(at path: String) throws -> (permissions: mode_t, owner: uid_t) {
        var info = stat()
        guard lstat(path, &info) == 0 else { throw BridgeError.system("lstat", errno) }
        return (info.st_mode & 0o7777, info.st_uid)
    }
}
