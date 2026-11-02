import AgenticCore
import Foundation

enum ShelfError: Error {
    case tooLarge

    var message: String {
        switch self {
        case .tooLarge: "Zu groß für die Ablage (höchstens 500 MB)."
        }
    }
}

/// A download that stops as soon as the announced or received size passes a limit, instead
/// of loading everything first (#84). The file is moved out of the session's temporary
/// location; the caller removes it.
final class LimitedDownload: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let limit: Int64
    private var continuation: CheckedContinuation<(URL, URLResponse), Error>?
    private var exceeded = false
    private let lock = NSLock()

    private init(limit: Int64) {
        self.limit = limit
    }

    static func start(_ url: URL, limit: Int64) async throws -> (URL, URLResponse) {
        let download = LimitedDownload(limit: limit)
        let session = URLSession(configuration: .ephemeral, delegate: download, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        return try await withCheckedThrowingContinuation { continuation in
            download.continuation = continuation
            session.downloadTask(with: url).resume()
        }
    }

    func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        let expected = totalBytesExpectedToWrite == NSURLSessionTransferSizeUnknown ? nil : totalBytesExpectedToWrite
        guard ShelfRules.exceedsLimit(expectedBytes: expected, receivedBytes: totalBytesWritten, limit: limit) else { return }
        lock.withLock { exceeded = true }
        downloadTask.cancel()
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let target = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        do {
            try FileManager.default.moveItem(at: location, to: target)
            finish(.success((target, downloadTask.response ?? URLResponse())))
        } catch {
            finish(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        finish(.failure(lock.withLock { exceeded } ? ShelfError.tooLarge : error))
    }

    private func finish(_ result: Result<(URL, URLResponse), Error>) {
        let continuation = lock.withLock {
            defer { self.continuation = nil }
            return self.continuation
        }
        continuation?.resume(with: result)
    }
}
