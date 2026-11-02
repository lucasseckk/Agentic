import Foundation
import Testing
@testable import AgenticCore

struct CodexAllowRuleTests {
    let cwd = "/Users/me/Developer/Agentic"

    func rule(_ command: Any, cwd: String? = nil) -> CodexAllowRule? {
        CodexAllowRule.candidate(toolName: "Bash", toolInput: ["command": command], cwd: cwd ?? self.cwd)
    }

    @Test func commandWithSubcommandGetsProgramAndSubcommand() {
        #expect(rule("git status --short")?.prefix == ["git", "status"])
        #expect(rule("swift test --filter Codex")?.prefix == ["swift", "test"])
        #expect(rule("xcodebuild -scheme Agentic")?.prefix == ["xcodebuild"])
        #expect(rule("ls Sources/Agentic")?.prefix == ["ls"])
    }

    @Test func quotedArgumentsAreFine() {
        #expect(rule(#"git commit -m "Fix: a; b && c""#)?.prefix == ["git", "commit"])
        #expect(rule("gh pr create --title 'A | B'")?.prefix == ["gh", "pr"])
    }

    @Test func shellSyntaxNeverGetsARule() {
        for command in [
            "git status; rm -rf ~", "swift build && open x", "git log | head", "echo $(whoami)", "git log `id`",
            "git status > out", #"git commit -m "$HOME""#, "git status\nrm x", "git add *", "cat ~/.ssh/id_rsa",
            "git status 'open", "FOO=1 git status",
        ] {
            #expect(rule(command) == nil, "\(command)")
        }
    }

    @Test func commandsThatCanDoAnythingAreAlwaysAsked() {
        for command in [
            "rm -rf build", "sudo ls", "python3 x.py", "bash script.sh", "curl https://x", "git reset --hard",
            "git clean -fdx", "gh api repos/x", "gh repo delete x", "npm run anything", "swift run", "make all",
            "git", "gh --version", "/bin/ls", "./scripts/install-app.sh", "env git status", "find . -delete",
        ] {
            #expect(rule(command) == nil, "\(command)")
        }
    }

    @Test func shellWrappersAreUnwrapped() {
        #expect(rule(["bash", "-lc", "git push origin main"])?.prefix == ["git", "push"])
        #expect(rule("zsh -lc 'git fetch origin'")?.prefix == ["git", "fetch"])
        #expect(rule(["/bin/zsh", "-lc", "git status && rm x"]) == nil)
        #expect(rule(["git", "status"])?.prefix == ["git", "status"])
        #expect(rule(["git", "status;rm"]) == nil)
    }

    @Test func storedRuleCoversSamePrefixInsideTheProjectOnly() {
        let stored = CodexAllowRule(kind: .command, prefix: ["git", "push"], directory: cwd)
        let words = CodexAllowRule.commandWords("git push origin main")
        #expect(stored.covers(rule("git push origin main")!, words: words))
        #expect(stored.covers(rule("git push", cwd: cwd + "/Sources")!, words: ["git", "push"]))
        #expect(!stored.covers(rule("git push", cwd: "/Users/me/Developer/AgenticOther")!, words: ["git", "push"]))
        #expect(!stored.covers(rule("git pull")!, words: ["git", "pull"]))
        #expect(!CodexAllowRule(kind: .command, prefix: [], directory: cwd).covers(rule("git pull")!, words: ["git", "pull"]))
    }

    @Test func patchesInsideTheProjectGetAFileRule() {
        let inside = "*** Begin Patch\n*** Update File: Sources/A.swift\n@@\n-a\n+b\n*** Add File: \(cwd)/docs/x.md\n+x\n*** End Patch"
        let edit = CodexAllowRule.candidate(toolName: "apply_patch", toolInput: ["command": inside], cwd: cwd)
        #expect(edit == CodexAllowRule(kind: .fileEdits, prefix: [], directory: cwd))
        #expect(edit?.title == "Dateiänderungen in Agentic")

        for path in ["../other/x", "/etc/hosts", "Sources/../../x"] {
            let outside = "*** Begin Patch\n*** Update File: \(path)\n*** End Patch"
            #expect(CodexAllowRule.candidate(toolName: "apply_patch", toolInput: ["command": outside], cwd: cwd) == nil, "\(path)")
        }
        #expect(CodexAllowRule.candidate(toolName: "apply_patch", toolInput: ["command": "not a patch"], cwd: cwd) == nil)
    }

    @Test func storeAddsOnceRemovesAndRechecksRequests() throws {
        let store = CodexAllowRuleStore(url: URL(filePath: "/tmp/agentic-rules-\(UUID().uuidString.prefix(8)).json"))
        defer { try? FileManager.default.removeItem(at: store.url) }
        let push = try #require(rule("git push"))
        try store.add(push)
        try store.add(push)
        #expect(store.load() == [push])
        #expect(store.allows(toolName: "Bash", toolInput: ["command": "git push origin x"], cwd: cwd))
        #expect(!store.allows(toolName: "Bash", toolInput: ["command": "git push; rm -rf ~"], cwd: cwd))
        try store.remove(push)
        #expect(store.load().isEmpty)
    }
}
