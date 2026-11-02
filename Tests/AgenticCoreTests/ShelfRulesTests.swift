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

    @Test func keepsNormalNames() {
        #expect(ShelfRules.safeFilename("Bericht 2026.pdf") == "Bericht 2026.pdf")
        #expect(ShelfRules.safeFilename("Bild (1).png") == "Bild (1).png")
    }

    @Test func traversalAndAbsolutePathsKeepOnlyTheName() {
        #expect(ShelfRules.safeFilename("../datei") == "datei")
        #expect(ShelfRules.safeFilename("../../Library/LaunchAgents/x.plist") == "x.plist")
        #expect(ShelfRules.safeFilename("/etc/passwd") == "passwd")
        #expect(ShelfRules.safeFilename("..\\..\\win.ini") == "win.ini")
        #expect(ShelfRules.safeFilename("ordner/") == "ordner")
    }

    @Test func emptyDotsAndHiddenNamesAreMadeSafe() {
        #expect(ShelfRules.safeFilename(nil) == ShelfRules.fallbackFilename)
        #expect(ShelfRules.safeFilename("") == ShelfRules.fallbackFilename)
        #expect(ShelfRules.safeFilename("..") == ShelfRules.fallbackFilename)
        #expect(ShelfRules.safeFilename("../..") == ShelfRules.fallbackFilename)
        #expect(ShelfRules.safeFilename(".zshrc") == "zshrc")
        #expect(ShelfRules.safeFilename("a\u{0}b:c\n.txt") == "abc.txt")
    }

    @Test func overlongNamesKeepTheirExtension() {
        let name = ShelfRules.safeFilename(String(repeating: "a", count: 400) + ".pdf")
        #expect(name.utf8.count == 200)
        #expect(name.hasSuffix(".pdf"))
    }

    @Test func destinationMustLieDirectlyInTheShelf() {
        let shelf = URL(fileURLWithPath: "/tmp/shelf", isDirectory: true)
        #expect(ShelfRules.isDirectChild(shelf.appending(path: "a.txt"), of: shelf))
        #expect(!ShelfRules.isDirectChild(shelf.appending(path: "../a.txt"), of: shelf))
        #expect(!ShelfRules.isDirectChild(shelf.appending(path: "sub/a.txt"), of: shelf))
        #expect(!ShelfRules.isDirectChild(shelf.appending(path: ".."), of: shelf))
    }

    @Test func downloadsStopOverTheLimit() {
        let limit: Int64 = 1000
        #expect(!ShelfRules.exceedsLimit(expectedBytes: 1000, receivedBytes: 0, limit: limit))
        #expect(ShelfRules.exceedsLimit(expectedBytes: 1001, receivedBytes: 0, limit: limit))
        #expect(!ShelfRules.exceedsLimit(expectedBytes: nil, receivedBytes: 1000, limit: limit))
        #expect(ShelfRules.exceedsLimit(expectedBytes: nil, receivedBytes: 1001, limit: limit))
        // A server announcing too little does not get past the limit.
        #expect(ShelfRules.exceedsLimit(expectedBytes: 10, receivedBytes: 1001, limit: limit))
        #expect(ShelfRules.maxSize == 500 * 1024 * 1024)
    }
}
