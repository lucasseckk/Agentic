@testable import AgenticCore
import Testing

struct AlwaysAllowScopeTests {
    private func suggestion(
        type: String = "addRules", behavior: String = "allow", destination: String = "localSettings",
        rules: [[String: Any]] = [["toolName": "Bash", "ruleContent": "npm test:*"]]
    ) -> [String: Any] {
        ["type": type, "behavior": behavior, "destination": destination, "rules": rules]
    }

    @Test func acceptsAConcreteRuleForTheRequestedTool() throws {
        let scope = try #require(AlwaysAllowScope.from(suggestions: [suggestion()], toolName: "Bash"))
        #expect(scope.title == "Bash(npm test:*) · dieses Projekt (lokal)")
        #expect(scope.permissionUpdates.first?["destination"] as? String == "localSettings")
    }

    @Test func dropsManipulatedAndUnknownSuggestions() {
        let cases: [[String: Any]] = [
            suggestion(type: "setMode"),
            suggestion(type: "addDirectories"),
            suggestion(type: "replaceRules"),
            suggestion(behavior: "deny"),
            suggestion(destination: "everywhere"),
            suggestion(rules: []),
            suggestion(rules: [["toolName": "Write", "ruleContent": "*"]]),
            suggestion(rules: [["toolName": "Bash", "ruleContent": "npm test:*"], ["toolName": "Edit"]]),
        ]
        for invalid in cases {
            #expect(AlwaysAllowScope.from(suggestions: [invalid], toolName: "Bash") == nil)
        }
        #expect(AlwaysAllowScope.from(suggestions: "kein Array", toolName: "Bash") == nil)
    }

    @Test func storedRulesMustNameSomethingConcrete() {
        for content in ["*", ":*", " * ", ""] {
            let stored = suggestion(rules: [["toolName": "Bash", "ruleContent": content]])
            #expect(AlwaysAllowScope.from(suggestions: [stored], toolName: "Bash") == nil)
        }
        let wholeToolStored = suggestion(rules: [["toolName": "Bash"]])
        #expect(AlwaysAllowScope.from(suggestions: [wholeToolStored], toolName: "Bash") == nil)
    }

    @Test func wholeToolOnlyForTheSession() throws {
        let session = suggestion(destination: "session", rules: [["toolName": "Bash"]])
        let scope = try #require(AlwaysAllowScope.from(suggestions: [session], toolName: "Bash"))
        #expect(scope.title == "Bash · nur diese Sitzung")
    }

    @Test func keepsValidSuggestionsAndDropsTheRest() throws {
        let scope = try #require(AlwaysAllowScope.from(
            suggestions: [suggestion(type: "setMode"), suggestion()], toolName: "Bash"
        ))
        #expect(scope.updates.count == 1)
    }

    @Test func fallbackOnlyForReadOnlyTools() {
        #expect(AlwaysAllowScope.from(suggestions: nil, toolName: "Read")?.title == "Read · nur diese Sitzung")
        #expect(AlwaysAllowScope.from(suggestions: nil, toolName: "Bash") == nil)
        #expect(AlwaysAllowScope.from(suggestions: nil, toolName: "Write") == nil)
    }
}
