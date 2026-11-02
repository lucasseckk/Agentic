import Foundation
import Testing
@testable import AgenticCore

struct ShelfRulesTests {
    @Test func filesExpireAfterFifteenMinutes() {
        let addedAt = Date(timeIntervalSince1970: 100)
        #expect(ShelfRules.expirationDate(addedAt: addedAt) == Date(timeIntervalSince1970: 1_000))
    }

    @Test func duplicateNamesGetIncrementingSuffixes() {
        let existing = Set(["Report.pdf", "Report 2.pdf", "notes"])
        #expect(ShelfRules.uniqueFilename("Report.pdf", existingNames: existing) == "Report 3.pdf")
        #expect(ShelfRules.uniqueFilename("notes", existingNames: existing) == "notes 2")
        #expect(ShelfRules.uniqueFilename("image.png", existingNames: existing) == "image.png")
    }
}
