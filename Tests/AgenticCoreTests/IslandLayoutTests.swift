import CoreGraphics
import Testing
@testable import AgenticCore

struct IslandLayoutTests {
    // MacBook Air 15": 1710 x 1112 points, notch 192 x 33 in the middle.
    let screen = CGRect(x: 0, y: 0, width: 1710, height: 1112)
    let left = CGRect(x: 0, y: 1079, width: 759, height: 33)
    let right = CGRect(x: 951, y: 1079, width: 759, height: 33)

    @Test func findsNotchBetweenAuxiliaryAreas() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right)
        #expect(layout.notch == CGRect(x: 759, y: 1079, width: 192, height: 33))
    }

    @Test func usesCenteredFallbackWithoutNotch() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: nil, auxiliaryTopRightArea: nil)
        #expect(layout.notch.midX == screen.midX)
        #expect(layout.notch.maxY == screen.maxY - IslandLayout.floatingGap)
        #expect(layout.notch.size == IslandLayout.fallbackNotchSize)
        #expect(layout.isFloating)
    }

    @Test func floatingPillHangsBelowMenuBar() {
        let external = CGRect(x: 1710, y: -200, width: 2560, height: 1440)
        let layout = IslandLayout(screenFrame: external, auxiliaryTopLeftArea: nil, auxiliaryTopRightArea: nil, menuBarHeight: 25)
        #expect(layout.notch.maxY == external.maxY - 25 - IslandLayout.floatingGap)
        #expect(layout.notch.midX == external.midX)
        #expect(layout.expandedRect.maxY == layout.notch.maxY)
        #expect(!IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right).isFloating)
    }

    @Test func collapsedRectMatchesNotchWithoutSideContent() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right)
        #expect(layout.collapsedRect(showsSides: false) == layout.notch)
    }

    @Test func collapsedRectAddsEarsForSideContent() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right)
        let rect = layout.collapsedRect(showsSides: true)
        #expect(rect.minX == 727)
        #expect(rect.maxX == 983)
        #expect(rect.height == 33)
    }

    @Test func menuHangsCenteredBelowTheNotchInsideThePanel() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right)
        let menu = layout.menuRect
        #expect(menu.midX == layout.notch.midX)
        #expect(menu.maxY == screen.maxY)
        #expect(menu.height == 33 + IslandLayout.menuSize.height)
        #expect(layout.panelFrame.contains(menu))
        #expect(layout.hoverRect(isExpanded: false, showsSides: true, showsMenu: true) == menu)
        #expect(layout.hoverRect(isExpanded: true, showsSides: true, showsMenu: true) == layout.expandedRect)
    }

    @Test func narrowerEarsShrinkTheCollapsedIsland() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right, earWidth: 24)
        let rect = layout.collapsedRect(showsSides: true)
        #expect(rect.minX == 735)
        #expect(rect.maxX == 975)
    }

    @Test func expandedRectIsCenteredAndTopAligned() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right)
        #expect(layout.expandedRect.midX == layout.notch.midX)
        #expect(layout.expandedRect.maxY == screen.maxY)
        #expect(layout.expandedRect.size == IslandLayout.expandedSize)
        #expect(layout.panelFrame == layout.expandedRect)
    }

    @Test func hoverRectDependsOnState() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right)
        let belowNotch = CGPoint(x: layout.notch.midX, y: 1000)
        #expect(!layout.hoverRect(isExpanded: false, showsSides: false).contains(belowNotch))
        #expect(layout.hoverRect(isExpanded: true, showsSides: false).contains(belowNotch))
    }

    @Test func hoverIncludesTheTopEdgeOfTheScreen() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right)
        let atTopEdge = CGPoint(x: layout.notch.midX, y: screen.maxY)
        #expect(layout.isHovering(atTopEdge, isExpanded: false, showsSides: false))
        #expect(layout.isHovering(atTopEdge, isExpanded: true, showsSides: false))
        #expect(!layout.isHovering(CGPoint(x: layout.notch.minX - 1, y: screen.maxY), isExpanded: false, showsSides: false))
    }
}
