import AgenticCore
import Foundation
import Observation

@MainActor
@Observable
final class IslandModel {
    let hub: AgentHub
    var layout: IslandLayout
    /// Ear width and edge softness of the collapsed island (#39).
    var islandStyle = IslandAppearance.Style.classic
    let calendarService = CalendarService()
    let musicService = MusicService()
    let hookMaintenance = HookMaintenance()
    let githubService = GitHubService()
    let shelfService = ShelfService()
    var isExpanded = false
    /// True while the collapsed island shows content beside the notch. Always on, since
    /// the status pill is always visible (PO decision); kept as a switch for the layout.
    var showsSides = true
    var selectedTab: IslandTab = .home
    /// While a request waits and the island is closed, a small menu hangs below the notch
    /// instead of the whole island opening (#53).
    /// New pull requests also wait there (#71); agent requests go first.
    var showsMenu: Bool { !isExpanded && (!hub.pendingRequests.isEmpty || pullRequestNotice != nil) }
    var pullRequestNotice: PullRequestNotice? { githubService.pendingPullRequests.first }
    /// The request whose reason field is open; the island then stays open and takes
    /// keyboard input until it is answered or closed.
    var editingReasonFor: UUID? {
        didSet {
            if (editingReasonFor == nil) != (oldValue == nil) {
                onKeyboardFocusChange?(editingReasonFor != nil)
            }
        }
    }

    @ObservationIgnored var onKeyboardFocusChange: ((Bool) -> Void)?

    init(hub: AgentHub, layout: IslandLayout) {
        self.hub = hub
        self.layout = layout
    }
}
