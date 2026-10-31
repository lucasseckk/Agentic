import AgenticCore
import Foundation
import Observation

/// Collects what the agents report through the bridge socket. The UI for requests
/// (#8) and the session list (#10) build on this.
@MainActor
@Observable
final class AgentHub {
    /// The latest event per session, keyed by session ID.
    private(set) var sessions: [String: SessionEvent] = [:]
    /// Unanswered requests, oldest first.
    private(set) var pendingRequests: [PermissionRequest] = []

    @ObservationIgnored private var server: BridgeServer?

    init() {
        do {
            server = try BridgeServer(handlers: .init(
                onEvent: { [weak self] event in Task { @MainActor in self?.receive(event) } },
                onRequest: { [weak self] request in Task { @MainActor in self?.receive(request) } },
                onWithdraw: { [weak self] id in Task { @MainActor in self?.withdraw(id) } }
            ))
        } catch {
            NSLog("Agentic: bridge socket unavailable: \(error)")
        }
    }

    func respond(to request: PermissionRequest, with decision: PermissionDecision) {
        pendingRequests.removeAll { $0.id == request.id }
        server?.respond(to: request.id, with: decision)
    }

    func stop() {
        server?.stop()
    }

    private func receive(_ event: SessionEvent) {
        if event.kind == .ended {
            sessions[event.session.sessionID] = nil
        } else {
            sessions[event.session.sessionID] = event
        }
    }

    private func receive(_ request: PermissionRequest) {
        pendingRequests.append(request)
    }

    private func withdraw(_ id: UUID) {
        pendingRequests.removeAll { $0.id == id }
    }
}
