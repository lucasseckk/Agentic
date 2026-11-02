import Testing
@testable import AgenticCore

struct EscalationTests {
    @Test(arguments: [
        (0.0, EscalationStage.happy), (59.9, .happy),
        (60, .impatient), (119.9, .impatient),
        (120, .angry), (176.9, .angry),
        (177, .leaving), (180, .leaving), (500, .leaving),
    ])
    func stagesForDefaultTimeout(elapsed: Double, stage: EscalationStage) {
        #expect(EscalationStage(elapsed: elapsed, timeout: 180) == stage)
    }

    @Test func stagesScaleWithTimeout() {
        #expect(EscalationStage(elapsed: 10, timeout: 30) == .impatient)
        #expect(EscalationStage(elapsed: 21, timeout: 30) == .angry)
    }

    @Test func leavingProgress() {
        #expect(EscalationStage.leavingProgress(elapsed: 100, timeout: 180) == 0)
        #expect(EscalationStage.leavingProgress(elapsed: 178.5, timeout: 180) == 0.5)
        #expect(EscalationStage.leavingProgress(elapsed: 200, timeout: 180) == 1)
    }
}

struct RequestTimeoutTests {
    @Test func defaultIsThreeMinutesWithStageChangesEverySixtySeconds() {
        let timeout = AgenticDefaults.defaultRequestTimeout
        #expect(timeout == 180)
        #expect(EscalationStage(elapsed: 59, timeout: timeout) == .happy)
        #expect(EscalationStage(elapsed: 60, timeout: timeout) == .impatient)
        #expect(EscalationStage(elapsed: 119, timeout: timeout) == .impatient)
        #expect(EscalationStage(elapsed: 120, timeout: timeout) == .angry)
        #expect(EscalationStage(elapsed: 177, timeout: timeout) == .leaving)
    }
}
