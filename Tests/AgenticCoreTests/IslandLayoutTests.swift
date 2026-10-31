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
        #expect(layout.notch.maxY == screen.maxY)
        #expect(layout.notch.size == IslandLayout.fallbackNotchSize)
    }

    @Test func collapsedRectMatchesNotchWithoutSideContent() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right)
        #expect(layout.collapsedRect(showsSides: false) == layout.notch)
    }

    @Test func collapsedRectAddsEarsForSideContent() {
        let layout = IslandLayout(screenFrame: screen, auxiliaryTopLeftArea: left, auxiliaryTopRightArea: right)
        let rect = layout.collapsedRect(showsSides: true)
        #expect(rect.minX == 759 - IslandLayout.earWidth)
        #expect(rect.maxX == 951 + IslandLayout.earWidth)
        #expect(rect.height == 33)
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
}
