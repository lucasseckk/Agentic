import CoreGraphics

/// How the collapsed island looks next to the notch.
public enum IslandAppearance: String, CaseIterable, Sendable {
    /// Fixed ears with hard edges, the look before #39.
    case classic
    /// Narrower ears with soft edges the brighter the display is, so the black island
    /// stands out less against the backlit menu bar.
    case adaptive

    public static let defaultsKey = "island.appearance"
    /// PO decision after trying both on the device (#51).
    public static let standard = IslandAppearance.adaptive

    /// Ear width and edge softness of the collapsed island.
    public struct Style: Equatable, Sendable {
        public var earWidth: CGFloat
        /// Radius of the fade at the island's sides and bottom; 0 means hard edges.
        public var feather: CGFloat

        public init(earWidth: CGFloat, feather: CGFloat) {
            self.earWidth = earWidth
            self.feather = feather
        }

        public static let classic = Style(earWidth: 32, feather: 0)
    }

    /// Up to this brightness the adaptive look equals the classic one.
    static let darkBrightness = 0.4
    static let minEarWidth: CGFloat = 24
    static let maxFeather: CGFloat = 5

    /// The style for a display brightness from 0 to 1, or `nil` if it is unknown
    /// (external screens). Steps of a tenth keep the island from twitching while the
    /// brightness slides.
    public func style(brightness: Double?) -> Style {
        guard self == .adaptive, let brightness else { return .classic }
        let linear = min(max((brightness - Self.darkBrightness) / (1 - Self.darkBrightness), 0), 1)
        let t = CGFloat((linear * 10).rounded() / 10)
        let classic = Style.classic
        return Style(
            earWidth: classic.earWidth - (classic.earWidth - Self.minEarWidth) * t,
            feather: Self.maxFeather * t
        )
    }

    public var title: String {
        switch self {
        case .classic: "Klassisch"
        case .adaptive: "An Helligkeit anpassen"
        }
    }
}
