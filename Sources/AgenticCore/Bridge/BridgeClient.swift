import Foundation

/// Sends bridge messages to the app. Blocking; meant for the short-lived bridge CLI.
public struct BridgeClient: Sendable {
    public var socketPath: String

    public init(socketPath: String = BridgeSocket.defaultPath) {
        self.socketPath = socketPath
    }

    /// Reports a session event without waiting for an answer.
    public func send(_ event: SessionEvent) throws {
        let socket = try UnixSocket.connect(to: socketPath)
        defer { socket.close() }
        try socket.writeLine(BridgeCoding.encode(BridgeMessage.event(event)))
    }

    /// Asks the app and blocks until the user answers. Throws `BridgeError.timedOut`
    /// after `timeout`; closing the connection withdraws the request in the app.
    public func ask(_ request: PermissionRequest, timeout: TimeInterval) throws -> PermissionDecision {
        let socket = try UnixSocket.connect(to: socketPath)
        defer { socket.close() }
        try socket.writeLine(BridgeCoding.encode(BridgeMessage.request(request)))
        let response = try BridgeCoding.decode(
            PermissionResponse.self,
            from: socket.readLine(timeout: timeout, maximumBytes: BridgeLimits.standard.maximumMessageBytes)
        )
        return try response.decision(matching: request.id)
    }
}

extension PermissionResponse {
    func decision(matching expectedID: UUID) throws -> PermissionDecision {
        guard requestID == expectedID else {
            throw BridgeError.responseIDMismatch(expected: expectedID, actual: requestID)
        }
        return decision
    }
}
