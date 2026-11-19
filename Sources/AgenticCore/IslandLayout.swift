import CoreGraphics

/// Geometry of the island in screen coordinates (origin bottom-left, like AppKit).
public struct IslandLayout: Equatable, Sendable {
    public static let expandedSize = CGSize(width: 630, height: 248)
    /// The small menu under the notch for a waiting request or a short notice; the height
    /// is what it adds below the notch.
    public static let menuSize = CGSize(width: 580, height: 64)
    /// Size of the floating pill on screens without a notch.
    public static let fallbackNotchSize = CGSize(width: 200, height: 32)
    /// Gap between the menu bar and the floating pill.
    public static let floatingGap: CGFloat = 6

    /// The hardware notch, or on screens without one the floating pill's core.
    public let notch: CGRect
    /// The screen has no notch: the island floats as a pill below the menu bar.
    public let isFloating: Bool
    /// Width added left and right of the notch when the island shows side content
    /// (status pill, music wave, agent figure).
    public let earWidth: CGFloat

    public init(notch: CGRect, isFloating: Bool = false, earWidth: CGFloat = IslandAppearance.Style.classic.earWidth) {
        self.notch = notch
        self.isFloating = isFloating
        self.earWidth = earWidth
    }

    /// Finds the notch from the screen's auxiliary top areas, the regions left and
    /// right of it. Without them the screen has no notch and the island floats
    /// centered just below the menu bar.
    public init(
        screenFrame: CGRect, auxiliaryTopLeftArea: CGRect?, auxiliaryTopRightArea: CGRect?, menuBarHeight: CGFloat = 0,
        earWidth: CGFloat = IslandAppearance.Style.classic.earWidth
    ) {
        self.earWidth = earWidth
        if let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea, right.minX > left.maxX {
            let height = max(left.height, right.height)
            notch = CGRect(x: left.maxX, y: screenFrame.maxY - height, width: right.minX - left.maxX, height: height)
            isFloating = false
        } else {
            let size = Self.fallbackNotchSize
            let top = screenFrame.maxY - menuBarHeight - Self.floatingGap
            notch = CGRect(x: screenFrame.midX - size.width / 2, y: top - size.height, width: size.width, height: size.height)
            isFloating = true
        }
    }

    /// The collapsed island: exactly the notch, widened by one ear on each side
    /// only while there is side content to show.
    public func collapsedRect(showsSides: Bool) -> CGRect {
        showsSides ? notch.insetBy(dx: -earWidth, dy: 0) : notch
    }

    /// The expanded island, centered under the notch and aligned to the top of the screen.
    public var expandedRect: CGRect {
        let width = max(Self.expandedSize.width, collapsedRect(showsSides: true).width)
        let height = max(Self.expandedSize.height, notch.height)
        return CGRect(x: notch.midX - width / 2, y: notch.maxY - height, width: width, height: height)
    }

    /// The small menu, centered under the notch and aligned to the top of the screen.
    public var menuRect: CGRect {
        let width = max(Self.menuSize.width, collapsedRect(showsSides: true).width)
        let height = notch.height + Self.menuSize.height
        return CGRect(x: notch.midX - width / 2, y: notch.maxY - height, width: width, height: height)
    }

    /// The panel always has the expanded size; the collapsed island is drawn inside it.
    public var panelFrame: CGRect { expandedRect }

    /// The area that keeps the island open (or opens it) while the cursor is inside.
    public func hoverRect(isExpanded: Bool, showsSides: Bool, showsMenu: Bool = false) -> CGRect {
        if isExpanded { return expandedRect }
        return showsMenu ? menuRect : collapsedRect(showsSides: showsSides)
    }

    /// Whether the cursor is in the hover area. Unlike `CGRect.contains` this includes
    /// the top edge: a cursor pushed against the top of the screen reports `y == maxY`,
    /// which is where fast or sideways movements into the notch end up.
    public func isHovering(_ point: CGPoint, isExpanded: Bool, showsSides: Bool, showsMenu: Bool = false) -> Bool {
        let rect = hoverRect(isExpanded: isExpanded, showsSides: showsSides, showsMenu: showsMenu)
        return point.x >= rect.minX && point.x < rect.maxX && point.y >= rect.minY && point.y <= rect.maxY
    }
}
