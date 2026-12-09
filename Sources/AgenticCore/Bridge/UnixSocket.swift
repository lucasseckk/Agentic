import Darwin
import Foundation

public enum BridgeError: Error, Equatable {
    /// No app listens on the socket; the agent should fall back to its terminal prompt.
    case appNotRunning
    /// Another app instance already listens on the socket.
    case alreadyRunning
    case timedOut
    case connectionClosed
    case messageTooLarge(maximumBytes: Int)
    case socketPathTooLong
    case responseIDMismatch(expected: UUID, actual: UUID)
    case insecurePermissions(String)
    case system(String, Int32)
}

/// Default socket location; `AGENTIC_SOCKET` overrides it (tests, multiple installs).
public enum BridgeSocket {
    public static var defaultPath: String {
        if let path = ProcessInfo.processInfo.environment["AGENTIC_SOCKET"], !path.isEmpty {
            return path
        }
        return FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Agentic/bridge.sock").path
    }
}

/// Minimal blocking wrapper around an AF_UNIX stream socket that exchanges JSON lines.
struct UnixSocket {
    let fd: Int32

    static func makeAddress(_ path: String) throws -> sockaddr_un {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = path.utf8CString.map { UInt8(bitPattern: $0) }
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else {
            throw BridgeError.socketPathTooLong
        }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        return address
    }

    static func open() throws -> UnixSocket {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw BridgeError.system("socket", errno) }
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        return UnixSocket(fd: fd)
    }

    static func connect(to path: String) throws -> UnixSocket {
        var address = try makeAddress(path)
        let socket = try open()
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(socket.fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard result == 0 else {
            let error = errno
            socket.close()
            throw (error == ENOENT || error == ECONNREFUSED) ? BridgeError.appNotRunning : BridgeError.system("connect", error)
        }
        return socket
    }

    func writeLine(_ data: Data) throws {
        var line = data
        line.append(0x0A)
        try line.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let written = Darwin.write(fd, buffer.baseAddress! + offset, buffer.count - offset)
                guard written > 0 else { throw BridgeError.system("write", errno) }
                offset += written
            }
        }
    }

    /// Reads up to the next newline. A nil timeout waits forever.
    func readLine(timeout: TimeInterval?, maximumBytes: Int) throws -> Data {
        let deadline = timeout.map { Date.now.addingTimeInterval($0) }
        var line = Data()
        var byte: UInt8 = 0
        while true {
            if let deadline {
                let remaining = deadline.timeIntervalSinceNow
                guard remaining > 0, try waitForInput(milliseconds: Int32(min(remaining * 1000, Double(Int32.max)))) else {
                    throw BridgeError.timedOut
                }
            }
            let count = Darwin.read(fd, &byte, 1)
            if count == 0 { throw BridgeError.connectionClosed }
            guard count > 0 else { throw BridgeError.system("read", errno) }
            if byte == 0x0A { return line }
            guard line.count < maximumBytes else {
                throw BridgeError.messageTooLarge(maximumBytes: maximumBytes)
            }
            line.append(byte)
        }
    }

    /// True when data (or a hangup) is ready; false on timeout. -1 waits forever.
    func waitForInput(milliseconds: Int32) throws -> Bool {
        var descriptor = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        while true {
            let result = poll(&descriptor, 1, milliseconds)
            if result >= 0 { return result > 0 }
            guard errno == EINTR else { throw BridgeError.system("poll", errno) }
        }
    }

    func shutdown() {
        _ = Darwin.shutdown(fd, SHUT_RDWR)
    }

    func close() {
        _ = Darwin.close(fd)
    }
}
