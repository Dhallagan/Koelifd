import Core
import Foundation
import Testing

@Suite("Koe: notifications, harness and storage")
struct KoePlumbingTests {
    @Test("A repeat reset re-aims the game at the new answers")
    func reconcile() {
        var game = Game(stakes: "Old fear", win: "Old dream", mission: "Old goal")
        GameRules.start(&game, title: "Old project", today: day(2026, 12, 1), calendar: utc)
        let direction = Direction(vision: "A studio", antiVision: "A desk job", yearGoal: "10 clients", currentFocus: "First client")
        GameRules.reconcile(&game, with: direction, today: day(2026, 12, 8), calendar: utc)
        #expect(game.mission == "10 clients")
        #expect(game.boss?.title == "First client")
        #expect(game.pastBosses.last?.title == "Old project")
    }

    @Test("Koe's messages reach the lock screen; the morning names today's quests")
    func lockScreen() {
        var state = started([Commitment(
            title: "Email 3 clients",
            schedule: .daily,
            checkInTime: TimeOfDay(hour: 17),
            createdAt: at(2026, 12, 1)
        )])
        state.koe.game.boss = BossFight(title: "First paying client", startsOn: day(2026, 12, 1), endsOn: day(2026, 12, 31))
        let plan = NotificationPlanner.plan(for: state, from: at(2026, 12, 2, 7), calendar: utc)
        #expect(plan.count { $0.category == .koe } >= 2)
        let morning = plan.first { $0.id == "brief-2026-12-02" }
        #expect(morning?.body.contains("Email 3 clients") == true)
        #expect(morning?.body.contains("First paying client") == true)
    }

    @Test("The harness keeps memory on the phone and rejects rewrites that drop quotes")
    func harness() {
        var state = started()
        state.koe.game.stakes = "A desk job"
        state.koe.remember("Hates mornings", key: "k", scope: .user, source: .feedback, at: at(2026, 12, 1))
        let schedule = AgentSchedule(
            id: "s",
            task: .silenceCheck,
            fireAt: at(2026, 12, 2, 10),
            origin: .developer,
            text: "You wrote: \"A desk job\"."
        )
        let claude = KoeContext.build(for: schedule, in: state, allowed: KoeEgress.toClaude)
        let device = KoeContext.build(for: schedule, in: state, allowed: KoeEgress.onDevice)
        #expect(claude?.prompt.contains("Hates mornings") == false)
        #expect(device?.instructions.contains("This job (silence)") == true)
        #expect(KoeContext.accept("Still refusing \"A desk job\"? One word.", for: schedule.text) != nil)
        #expect(KoeContext.accept("Hey! Just checking in.", for: schedule.text) == nil)
    }

    @Test("Older saved data decodes; the agent and its message kinds round-trip")
    func storage() throws {
        var legacy = started()
        legacy.agentState = nil
        let old = try JSONDecoder().decode(LifeState.self, from: JSONEncoder().encode(legacy))
        #expect(old.agentState == nil)
        #expect(old.koe.policy.dailyBudget == 4)

        var state = started()
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 21), calendar: utc)
        state.thread.append(ThreadMessage(at: at(2026, 12, 2, 21), author: .coach, text: "?", kind: .proposal(approvalID: UUID())))
        let decoded = try JSONDecoder().decode(LifeState.self, from: JSONEncoder().encode(state))
        #expect(decoded == state)
    }
}
