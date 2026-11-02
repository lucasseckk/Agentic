import AgenticCore
import Testing

struct IslandAppearanceTests {
    @Test func classicIgnoresBrightness() {
        #expect(IslandAppearance.classic.style(brightness: 1) == .classic)
    }

    @Test func adaptiveWithoutBrightnessStaysClassic() {
        #expect(IslandAppearance.adaptive.style(brightness: nil) == .classic)
    }

    @Test func adaptiveIsClassicOnDarkDisplays() {
        #expect(IslandAppearance.adaptive.style(brightness: 0.2) == .classic)
        #expect(IslandAppearance.adaptive.style(brightness: 0.4) == .classic)
    }

    @Test func adaptiveNarrowsAndSoftensAtFullBrightness() {
        let style = IslandAppearance.adaptive.style(brightness: 1)
        #expect(style.earWidth == 24)
        #expect(style.feather == 5)
    }

    @Test func adaptiveChangesInSteps() {
        #expect(IslandAppearance.adaptive.style(brightness: 0.7) == IslandAppearance.adaptive.style(brightness: 0.71))
        let half = IslandAppearance.adaptive.style(brightness: 0.7)
        #expect(half.earWidth == 28)
        #expect(half.feather == 2.5)
    }
}
