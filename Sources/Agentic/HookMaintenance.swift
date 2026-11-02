import AgenticCore
import Foundation
import Observation

/// Keeps installed hooks current without the settings: at launch and every 10 minutes it
/// rewrites hooks that are outdated for this app or point to an app that no longer exists.
/// Hooks the user never installed, or that belong to another existing build, are left alone.
@MainActor
@Observable
final class HookMaintenance {
    enum Outcome: Equatable {
        case current
        case updated
        case notInstalled
        case failed(String)
    }

    static let interval: TimeInterval = 10 * 60

    private let setups = Dictionary(uniqueKeysWithValues: HookDialect.allCases.map { ($0, HookSetup(dialect: $0)) })
    /// Result of the last manual refresh per agent, shown briefly on the button.
    private(set) var lastOutcome: [HookDialect: Outcome] = [:]
    @ObservationIgnored private var timer: Timer?

    init() {
        updateOutdated()
        timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateOutdated() }
        }
    }

    /// The dialect whose hooks serve `agent`, nil for custom agents.
    static func dialect(forAgent agent: String) -> HookDialect? {
        HookDialect.allCases.first { $0.agent == agent }
    }

    /// Updates every installed but outdated hook file.
    func updateOutdated() {
        for dialect in HookDialect.allCases {
            _ = update(dialect, automatic: true)
        }
    }

    /// The button in an agent tab: checks and, if needed, rewrites that agent's hooks.
    @discardableResult
    func refresh(_ dialect: HookDialect) -> Outcome {
        let outcome = update(dialect, automatic: false)
        lastOutcome[dialect] = outcome
        return outcome
    }

    func clearOutcome(_ dialect: HookDialect) {
        lastOutcome[dialect] = nil
    }

    /// The button may also take over hooks of another build; the timer may not.
    private func update(_ dialect: HookDialect, automatic: Bool) -> Outcome {
        guard let setup = setups[dialect] else { return .notInstalled }
        setup.refresh()
        guard setup.isInstalled else { return .notInstalled }
        guard automatic ? setup.needsAutomaticUpdate : setup.needsUpdate else { return .current }
        setup.install()
        if let error = setup.errorMessage { return .failed(error) }
        return .updated
    }
}
