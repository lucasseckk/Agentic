import AgenticCore
import AppKit
import Observation

/// Collects what the agents report through the bridge socket. The UI for requests
/// (#8) and the session list (#10) build on this.
@MainActor
@Observable
final class AgentHub {
    /// Sessions and their status, which also drives the status pill.
    private(set) var tracker = SessionTracker()
    /// Unanswered requests, oldest first.
    private(set) var pendingRequests: [PermissionRequest] = []

    @ObservationIgnored private var server: BridgeServer?
    @ObservationIgnored private var cleanupTimer: Timer?
    /// Sessions that ended without SessionEnd (closed terminal, crash) disappear after this.
    private static let staleSessionAge: TimeInterval = 6 * 60 * 60

    init() {
        do {
            server = try BridgeServer(handlers: .init(
                onEvent: { [weak self] event in Task { @MainActor in self?.receive(event) } },
                onRequest: { [weak self] request in Task { @MainActor in self?.receive(request) } },
                onWithdraw: { [weak self] id in Task { @MainActor in self?.withdraw(id) } }
            ))
        } catch BridgeError.alreadyRunning {
            // Two islands would overlap at the notch; the running instance wins.
            NSLog("Agentic: another instance is already running, quitting")
            NSApplication.shared.terminate(nil)
        } catch {
            NSLog("Agentic: bridge socket unavailable: \(error)")
        }
        cleanupTimer = Timer.scheduledTimer(withTimeInterval: 5 * 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tracker.removeStale(olderThan: Self.staleSessionAge) }
        }
    }

    /// How long the bridge waits before it gives up; both read the shared setting.
    static var requestTimeout: TimeInterval { AgenticDefaults.requestTimeout }

    func requests(forAgent agent: String) -> [PermissionRequest] {
        pendingRequests.filter { $0.session.agent == agent }
    }

    func respond(to request: PermissionRequest, with decision: PermissionDecision) {
        guard pendingRequests.contains(where: { $0.id == request.id }) else { return }
        pendingRequests.removeAll { $0.id == request.id }
        tracker.requestAnswered(request)
        server?.respond(to: request.id, with: decision)
    }

    /// Called when the user opens the island: seen timeouts no longer turn the pill red.
    func acknowledgeTimeouts() {
        tracker.acknowledgeTimeouts()
    }

    /// Answers the oldest request from a global shortcut, if the shortcut applies to it.
    func answerOldest(_ answer: QuickAnswer) {
        guard let request = pendingRequests.first, let decision = answer.decision(for: request) else { return }
        respond(to: request, with: decision)
    }

    func stop() {
        server?.stop()
    }

    private func receive(_ event: SessionEvent) {
        tracker.apply(event)
    }

    private func receive(_ request: PermissionRequest) {
        pendingRequests.append(request)
        tracker.requestOpened(request)
    }

    private func withdraw(_ id: UUID) {
        guard let request = pendingRequests.first(where: { $0.id == id }) else { return }
        pendingRequests.removeAll { $0.id == id }
        tracker.requestWithdrawn(request, timeout: Self.requestTimeout)
    }
}
