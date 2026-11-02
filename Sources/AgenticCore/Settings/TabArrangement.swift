/// Order and visibility of the island's tabs, set in the settings (#56).
public struct TabArrangement: Equatable, Sendable {
    public static let orderKey = "tabs.order"
    public static let hiddenKey = "tabs.hidden"

    /// Every tab exactly once.
    public private(set) var order: [IslandTab]
    /// Never all tabs: at least one stays visible.
    public private(set) var hidden: Set<IslandTab>

    public init(order: [IslandTab] = IslandTab.allCases, hidden: Set<IslandTab> = []) {
        var seen = Set<IslandTab>()
        let known = order.filter { seen.insert($0).inserted }
        self.order = known + IslandTab.allCases.filter { !seen.contains($0) }
        self.hidden = hidden.count >= IslandTab.allCases.count ? hidden.subtracting([self.order[0]]) : hidden
    }

    /// Reads the comma-separated values from the defaults; unknown names are ignored.
    public init(orderValue: String?, hiddenValue: String?) {
        self.init(order: Self.tabs(in: orderValue), hidden: Set(Self.tabs(in: hiddenValue)))
    }

    public var orderValue: String { order.map(\.rawValue).joined(separator: ",") }
    public var hiddenValue: String { order.filter(hidden.contains).map(\.rawValue).joined(separator: ",") }

    /// The tabs in the island; `shown` are hidden tabs that appear anyway, e.g. an agent
    /// tab while its agent waits for an answer.
    public func visibleTabs(showing shown: Set<IslandTab> = []) -> [IslandTab] {
        order.filter { !hidden.contains($0) || shown.contains($0) }
    }

    /// The tab the island shows for a selection: the selection itself if it is visible,
    /// otherwise the first visible tab.
    public func tab(for selection: IslandTab, showing shown: Set<IslandTab> = []) -> IslandTab {
        let visible = visibleTabs(showing: shown)
        return visible.contains(selection) ? selection : visible[0]
    }

    public func isHidden(_ tab: IslandTab) -> Bool { hidden.contains(tab) }

    /// Hiding the last visible tab is refused.
    public mutating func setHidden(_ tab: IslandTab, _ isHidden: Bool) {
        if isHidden {
            guard visibleTabs().count > 1 || hidden.contains(tab) else { return }
            hidden.insert(tab)
        } else {
            hidden.remove(tab)
        }
    }

    /// Moves tabs like a list's drag and drop: `destination` is the index before the move.
    public mutating func move(fromOffsets source: [Int], toOffset destination: Int) {
        let moving = source.sorted().map { order[$0] }
        let before = order[..<min(destination, order.count)].filter { !moving.contains($0) }
        let after = order[min(destination, order.count)...].filter { !moving.contains($0) }
        order = before + moving + after
    }

    private static func tabs(in value: String?) -> [IslandTab] {
        (value ?? "").split(separator: ",").compactMap { IslandTab(rawValue: String($0)) }
    }
}
