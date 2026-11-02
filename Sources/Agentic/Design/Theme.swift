import SwiftUI

/// Design tokens from docs/design.md. Views use these instead of literal values.
enum Theme {
    enum Colors {
        static let background = Color.black
        static let textPrimary = Color.white
        static let textSecondary = Color.white.opacity(0.55)
        static let textTertiary = Color.white.opacity(0.35)
        static let fill = Color.white.opacity(0.12)
        static let accent = Color.blue

        static let statusGreen = Color(red: 0x34 / 255, green: 0xC7 / 255, blue: 0x59 / 255)
        static let statusYellow = Color(red: 0xFF / 255, green: 0xCC / 255, blue: 0x00 / 255)
        static let statusRed = Color(red: 0xFF / 255, green: 0x45 / 255, blue: 0x3A / 255)
        static let statusGray = Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0x93 / 255)
    }

    enum Fonts {
        static let title = Font.system(size: 15, weight: .semibold)
        static let body = Font.system(size: 13)
        static let mono = Font.system(size: 13, design: .monospaced)
        static let tab = Font.system(size: 15, weight: .semibold)
        static let month = Font.system(size: 30, weight: .bold)
        static let caption = Font.system(size: 11, weight: .semibold)
    }

    enum Metrics {
        static let collapsedBottomRadius: CGFloat = 10
        static let collapsedShoulderRadius: CGFloat = 6
        static let expandedBottomRadius: CGFloat = 38
        static let expandedShoulderRadius: CGFloat = 18
        static let contentPadding: CGFloat = 28
        static let capsuleHeight: CGFloat = 32
        static let capsulePadding: CGFloat = 14
        static let artworkSize: CGFloat = 96
        static let artworkRadius: CGFloat = 16
        static let rowHeight: CGFloat = 36
        static let rowSpacing: CGFloat = 12
        static let statusPillSize: CGFloat = 8
        /// Symbols in the expanded island: gear, music controls.
        static let iconSize: CGFloat = 17
        /// Spacing between the tab bar and the tab content.
        static let sectionSpacing: CGFloat = 20
    }

    enum Animations {
        static let island = Animation.spring(duration: 0.35, bounce: 0.2)
        static let standard = Animation.easeInOut(duration: 0.2)
    }
}
