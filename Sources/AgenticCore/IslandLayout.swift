import CoreGraphics

/// Geometry of the island in screen coordinates (origin bottom-left, like AppKit).
public struct IslandLayout: Equatable, Sendable {
    /// Width of the area left and right of the notch (status pill / wave / figure).
    public static let earWidth: CGFloat = 36
    public static let expandedSize = CGSize(width: 560, height: 220)
    /// Notch size assumed on screens without a notch.
    public static let fallbackNotchSize = CGSize(width: 200, height: 32)

    /// The hardware notch.
    public let notch: CGRect

    public init(notch: CGRect) {
        self.notch = notch
    }

    /// Finds the notch from the screen's auxiliary top areas, the regions left and
    /// right of it. Without them the screen has no notch and a centered fallback is used.
    public init(screenFrame: CGRect, auxiliaryTopLeftArea: CGRect?, auxiliaryTopRightArea: CGRect?) {
        if let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea, right.minX > left.maxX {
            let height = max(left.height, right.height)
            notch = CGRect(x: left.maxX, y: screenFrame.maxY - height, width: right.minX - left.maxX, height: height)
        } else {
            let size = Self.fallbackNotchSize
            notch = CGRect(x: screenFrame.midX - size.width / 2, y: screenFrame.maxY - size.height, width: size.width, height: size.height)
        }
    }

    /// The collapsed island: the notch widened by one ear on each side.
    public var collapsedRect: CGRect {
        notch.insetBy(dx: -Self.earWidth, dy: 0)
    }

    /// The expanded island, centered under the notch and aligned to the top of the screen.
    public var expandedRect: CGRect {
        let width = max(Self.expandedSize.width, collapsedRect.width)
        let height = max(Self.expandedSize.height, notch.height)
        return CGRect(x: notch.midX - width / 2, y: notch.maxY - height, width: width, height: height)
    }

    /// The panel always has the expanded size; the collapsed island is drawn inside it.
    public var panelFrame: CGRect { expandedRect }

    /// The area that keeps the island open (or opens it) while the cursor is inside.
    public func hoverRect(isExpanded: Bool) -> CGRect {
        isExpanded ? expandedRect : collapsedRect
    }
}
