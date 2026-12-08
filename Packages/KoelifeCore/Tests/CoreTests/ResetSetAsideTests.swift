import Core
import Foundation
import Testing

@Suite("A reset started before onboarding can be set aside for the jump")
struct ResetSetAsideTests {
    private func stuck(phase: ResetPhase = .morning) -> LifeState {
        LifeState(reset: ResetSession(
            startedAt: at(2026, 12, 5), phase: phase, morningIndex: 3, answers: ["av1": "A low hum", "av2": "Same desk"]
        ))
    }

    @Test("Before onboarding, a reset under way owns the screen until it's set aside")
    func setAside() {
        var state = stuck()
        #expect(state.resetPhaseBeforeOnboarding == .morning)
        ResetFlow.setAside(&state, at: at(2026, 12, 8))
        #expect(state.resetPhaseBeforeOnboarding == nil)
        #expect(state.reset?.setAsideAt == at(2026, 12, 8))
        // Every answer and the place in the morning stay.
        #expect(state.reset?.answers == ["av1": "A low hum", "av2": "Same desk"])
        #expect(state.reset?.morningIndex == 3)
        #expect(state.reset?.phase == .morning)
    }

    @Test("Nothing to set aside after onboarding or without a reset under way")
    func noOp() {
        var onboarded = stuck()
        onboarded.settings.onboardingDone = true
        ResetFlow.setAside(&onboarded, at: at(2026, 12, 8))
        #expect(onboarded.reset?.setAsideAt == nil)
        var fresh = LifeState()
        ResetFlow.setAside(&fresh, at: at(2026, 12, 8))
        #expect(fresh.reset == nil)
    }

    @Test("The jump finishes on top of a set-aside reset, which waits for the coach")
    func jumpThenContinue() {
        var state = stuck()
        ResetFlow.setAside(&state, at: at(2026, 12, 8))
        let finished = ResetFlow.finishJump(
            &state, autopilot: ["ap.desk"], wants: ["w.make"], firstMove: "Write 500 words every day",
            at: at(2026, 12, 8, 10), calendar: utc
        )
        #expect(finished)
        #expect(state.hasStarted)
        #expect(state.reset?.isUnderWay == true)
        #expect(state.reset?.answers.count == 2)
    }

    @Test("A set-aside reset day sends no interrupts")
    func noInterrupts() {
        var state = stuck(phase: .day)
        state.reset?.interruptTimes = [at(2026, 12, 8, 12), at(2026, 12, 8, 15)]
        #expect(!NotificationPlanner.plan(for: state, from: at(2026, 12, 8, 9), calendar: utc).isEmpty)
        ResetFlow.setAside(&state, at: at(2026, 12, 8, 9))
        #expect(NotificationPlanner.plan(for: state, from: at(2026, 12, 8, 9), calendar: utc).isEmpty)
    }

    @Test("Saved files from before the field still decode")
    func decodesOldFiles() throws {
        let old = try JSONEncoder().encode(stuck())
        #expect(String(bytes: old, encoding: .utf8)?.contains("setAsideAt") == false)
        let decoded = try JSONDecoder().decode(LifeState.self, from: old)
        #expect(decoded.reset?.setAsideAt == nil)
        #expect(decoded.resetPhaseBeforeOnboarding == .morning)
    }
}
