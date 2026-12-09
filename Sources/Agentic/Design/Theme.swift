import SwiftUI

/// Design tokens from docs/design.md. Views use these instead of literal values.
enum Theme {
    enum Colors {
        static let background = Color.black
        static let textPrimary = Color.white
        static let textSecondary = Color.white.opacity(0.55)
        static let textTertiary = Color.white.opacity(0.35)
        static let fill = Color.white.opacity(0.12)
        /// Background of a session card in an agent tab.
        static let cardFill = Color.white.opacity(0.06)
        static let accent = Color.blue

        static let statusGreen = Color(red: 0x34 / 255, green: 0xC7 / 255, blue: 0x59 / 255)
        /// GitHub's merge colour, for merge notices.
        static let mergePurple = Color(red: 0xA3 / 255, green: 0x71 / 255, blue: 0xF7 / 255)
        static let statusYellow = Color(red: 0xFF / 255, green: 0xCC / 255, blue: 0x00 / 255)
        static let statusRed = Color(red: 0xFF / 255, green: 0x45 / 255, blue: 0x3A / 255)
        static let statusGray = Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0x93 / 255)
    }

    enum Fonts {
        static let title = Font.system(size: 13, weight: .semibold)
        static let body = Font.system(size: 12)
        static let mono = Font.system(size: 12, design: .monospaced)
        static let tab = Font.system(size: 13, weight: .semibold)
        static let month = Font.system(size: 24, weight: .bold)
        static let caption = Font.system(size: 10, weight: .semibold)
    }

    enum Metrics {
        static let collapsedBottomRadius: CGFloat = 10
        static let collapsedShoulderRadius: CGFloat = 6
        static let expandedBottomRadius: CGFloat = 30
        static let expandedShoulderRadius: CGFloat = 14
        static let contentPadding: CGFloat = 20
        /// The small menu below the notch for requests and notices.
        static let menuBottomRadius: CGFloat = 24
        static let menuPadding: CGFloat = 18
        static let capsuleHeight: CGFloat = 26
        static let capsulePadding: CGFloat = 11
        static let artworkSize: CGFloat = 72
        static let artworkRadius: CGFloat = 12
        static let rowHeight: CGFloat = 28
        static let rowSpacing: CGFloat = 9
        /// Session cards in an agent tab.
        static let cardRadius: CGFloat = 12
        static let cardPadding: CGFloat = 10
        static let cardSpacing: CGFloat = 6
        static let sessionDotSize: CGFloat = 7
        /// Status capsule next to the project name.
        static let badgeHeight: CGFloat = 16
        static let statusPillSize: CGFloat = 8
        /// Symbols in the expanded island: gear, music controls.
        static let iconSize: CGFloat = 14
        /// Spacing between the tab bar and the tab content.
        static let sectionSpacing: CGFloat = 14
    }

    enum Animations {
        static let island = Animation.spring(duration: 0.35, bounce: 0.2)
        static let standard = Animation.easeInOut(duration: 0.2)
    }
}
