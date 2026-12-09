import Core
import Foundation
import Testing

private func kinds(_ state: LifeState) -> (interrupts: Int, proposals: Int) {
    var interrupts = 0
    var proposals = 0
    for message in state.thread {
        switch message.kind {
        case .interrupt: interrupts += 1
        case .proposal: proposals += 1
        default: break
        }
    }
    return (interrupts, proposals)
}

private func daily(_ title: String, since created: DayKey, doneOn: DayKey) -> Commitment {
    var commitment = Commitment(
        title: title, schedule: .daily, checkInTime: TimeOfDay(hour: 9), createdAt: at(created.year, created.month, created.day, 7)
    )
    commitment.history = [CheckIn(day: doneOn, outcome: .done, at: at(doneOn.year, doneOn.month, doneOn.day, 9))]
    return commitment
}

@Suite("Koe: the game")
struct KoeGameTests {
    @Test("The game is seeded from the reset without overwriting what's there")
    func seeding() {
        var game = Game(stakes: "Mine")
        let direction = Direction(
            vision: "My own studio.\nMore.",
            antiVision: "A desk job",
            yearGoal: "10 clients",
            currentFocus: "Land the first client"
        )
        GameRules.seed(&game, from: direction, today: day(2026, 12, 2), calendar: utc)
        #expect(game.stakes == "Mine")
        #expect(game.win == "My own studio.")
        #expect(game.mission == "10 clients")
        #expect(game.boss?.title == "Land the first client")
        // Fewer than 10 days left in December? No: 29 left, so it ends Dec 31.
        #expect(game.boss?.endsOn == day(2026, 12, 31))
        #expect(GameRules.defaultEnd(from: day(2026, 12, 25), calendar: utc) == day(2027, 1, 31))
    }

    @Test("A commitment serves the boss fight when linked or when it shares a meaningful word")
    func serves() {
        let boss = BossFight(title: "Land the first paying client", startsOn: day(2026, 12, 1), endsOn: day(2026, 12, 31))
        let emails = Commitment(title: "Email 3 clients", createdAt: at(2026, 12, 1))
        let gym = Commitment(title: "Gym", createdAt: at(2026, 12, 1))
        #expect(GameRules.serves(emails, boss))
        #expect(!GameRules.serves(gym, boss))
        var linked = boss
        linked.quests.insert(gym.id)
        #expect(GameRules.serves(gym, linked))
    }
}

@Suite("Koe: schedules and runtime")
struct KoeRuntimeTests {
    @Test("Interrupts every day: repeatable times, in waking hours, at least two hours apart")
    func interrupts() {
        let state = started()
        let first = KoeClock.schedules(for: day(2026, 12, 2), in: state, calendar: utc).filter(\.isInterrupt)
        let again = KoeClock.schedules(for: day(2026, 12, 2), in: state, calendar: utc).filter(\.isInterrupt)
        #expect(first.count == 2)
        #expect(first == again)
        let hours = first.map { utc.component(.hour, from: $0.fireAt) }
        #expect(hours.allSatisfy { (10 ..< 20).contains($0) })
        #expect(abs(hours[0] - hours[1]) >= 2)
        let tomorrow = KoeClock.schedules(for: day(2026, 12, 3), in: state, calendar: utc).filter(\.isInterrupt)
        #expect(tomorrow.map(\.text) != first.map(\.text) || tomorrow.map(\.fireAt) != first.map(\.fireAt))
    }

    @Test("Interrupts quote the person's own stakes and win")
    func interruptWording() {
        let game = Game(stakes: "A desk job I resent at 45.", win: "My own studio")
        let prompt = KoeVoice.interruptPrompts.first { $0.id == "in3" }
        let text = prompt.map { KoeVoice.interrupt($0, game: game, direction: Direction()) }
        #expect(text == "Am I moving toward \"A desk job I resent at 45\" or \"My own studio\"?")
    }

    @Test("Due interrupts are delivered once each, within the daily budget")
    func delivery() {
        var state = started()
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 21), calendar: utc)
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 21, 5), calendar: utc)
        #expect(kinds(state).interrupts == 2)
        #expect(state.koe.sent(on: day(2026, 12, 2)) == 2)

        var tight = started()
        tight.koe.policy.dailyBudget = 1
        KoeRuntime.handle(.tick, in: &tight, at: at(2026, 12, 2, 21), calendar: utc)
        #expect(kinds(tight).interrupts == 1)
        #expect(tight.koe.traces.last?.steps.contains { $0.contains("budget") } == true)
    }

    @Test("Paused, Koe sends nothing on its own")
    func killSwitch() {
        var state = started()
        state.koe.policy.paused = true
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 21), calendar: utc)
        #expect(kinds(state).interrupts == 0)
        #expect(NotificationPlanner.plan(for: state, from: at(2026, 12, 2, 8), calendar: utc).allSatisfy { $0.category != .koe })
    }

    @Test("Quiet hours push a message to their end")
    func quietHours() {
        let policy = KoePolicy(quietStart: TimeOfDay(hour: 22), quietEnd: TimeOfDay(hour: 7))
        #expect(policy.isQuiet(at(2026, 12, 2, 23), calendar: utc))
        #expect(policy.isQuiet(at(2026, 12, 2, 6), calendar: utc))
        #expect(!policy.isQuiet(at(2026, 12, 2, 12), calendar: utc))
    }

    @Test("Events wait in the inbox until drained; interactive ones go first; heartbeats collapse")
    func inbox() {
        var state = started()
        KoeRuntime.enqueue(.heartbeat, in: &state, at: at(2026, 12, 2, 12))
        KoeRuntime.enqueue(.heartbeat, in: &state, at: at(2026, 12, 2, 12, 1))
        KoeRuntime.enqueue(.opened, in: &state, at: at(2026, 12, 2, 12, 2))
        #expect(state.koe.inbox.count == 2)
        KoeRuntime.drain(&state, at: at(2026, 12, 2, 12, 3), calendar: utc)
        #expect(state.koe.inbox.isEmpty)
        #expect(state.koe.lastUserActivity == at(2026, 12, 2, 12, 2))
    }
}

@Suite("Koe: signals and proposals")
struct KoeSignalTests {
    @Test("Two slips: Koe asks what the person is protecting, once")
    func hiddenGoal() {
        var state = started([daily("Send 3 cold emails", since: day(2026, 11, 29), doneOn: day(2026, 11, 29))])
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 9, 30), calendar: utc)
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 9, 45), calendar: utc)
        #expect(state.thread.count { $0.text.contains("slipped twice") } == 1)
    }

    @Test("Three slips: a shrink proposal; Make it smaller renames the commitment")
    func shrink() {
        let write = daily("Write 1000 words", since: day(2026, 11, 28), doneOn: day(2026, 11, 28))
        var state = started([write])
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 9, 30), calendar: utc)
        let approval = state.koe.approvals.first
        #expect(approval?.kind == .shrink(commitmentID: write.id))
        #expect(kinds(state).proposals == 1)
        guard let approval else { return }
        KoeRuntime.decide(approval.id, option: 0, in: &state, at: at(2026, 12, 2, 10), calendar: utc)
        #expect(state.koe.awaitingShrinkFor == write.id)
        #expect(KoeRuntime.intercept("Write 1 sentence", in: &state, at: at(2026, 12, 2, 10, 1), calendar: utc))
        #expect(state.commitment(write.id)?.title == "Write 1 sentence")
        #expect(state.koe.awaitingShrinkFor == nil)
        // A second answer to the same card does nothing.
        #expect(!KoeRuntime.decide(approval.id, option: 1, in: &state, at: at(2026, 12, 2, 10, 2), calendar: utc))
        #expect(state.commitment(write.id)?.status == .active)
    }

    @Test("The boss fight ends with a proposal; the next message starts the next fight")
    func bossOver() {
        var state = started()
        state.koe.game.boss = BossFight(title: "First client", startsOn: day(2026, 11, 2), endsOn: day(2026, 12, 2))
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 20), calendar: utc)
        guard let approval = state.koe.approvals.first(where: {
            if case .bossOver = $0.kind {
                true
            } else {
                false
            }
        }) else {
            Issue.record("No boss-over proposal")
            return
        }
        KoeRuntime.decide(approval.id, option: 0, in: &state, at: at(2026, 12, 2, 20, 5), calendar: utc)
        #expect(state.koe.game.pastBosses.last?.result == .won)
        #expect(state.koe.awaitingNextBoss)
        #expect(KoeRuntime.intercept("Ship the landing page", in: &state, at: at(2026, 12, 2, 20, 6), calendar: utc))
        #expect(state.koe.game.boss?.title == "Ship the landing page")
    }

    @Test("An old boss-over card can't end the fight that replaced it")
    func staleBossCard() {
        var state = started()
        let boss = BossFight(title: "First client", startsOn: day(2026, 11, 2), endsOn: day(2026, 12, 2))
        let bossID = boss.id
        state.koe.game.boss = boss
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 20), calendar: utc)
        guard let approval = state.koe.approvals.first(where: { $0.kind == .bossOver(bossID: bossID) }) else {
            Issue.record("No boss-over proposal")
            return
        }
        GameRules.start(&state.koe.game, title: "Ship the landing page", today: day(2026, 12, 3), calendar: utc)
        KoeRuntime.decide(approval.id, option: 1, in: &state, at: at(2026, 12, 3, 9), calendar: utc)
        #expect(state.koe.game.boss?.title == "Ship the landing page")
        #expect(state.koe.game.boss?.result == nil)
    }

    @Test("Once a fight ends, the reset's focus doesn't come back as a new one")
    func bossSeededOnce() {
        var game = Game()
        let direction = Direction(vision: "", antiVision: "", yearGoal: "", currentFocus: "Land the first client")
        GameRules.seed(&game, from: direction, today: day(2026, 12, 2), calendar: utc)
        #expect(game.boss != nil)
        GameRules.end(&game, result: .won)
        GameRules.seed(&game, from: direction, today: day(2026, 12, 3), calendar: utc)
        #expect(game.boss == nil)
    }

    @Test("Forgetting the import removes the memories copied from it")
    func forgetImport() {
        var state = started()
        state.aboutYou = AboutYou(
            text: "**1. Who you are now**\nA designer in Denver.\n\n**2. What you keep tolerating**\nEvenings on the phone.",
            importedAt: at(2026, 12, 1)
        )
        KoeSeeding.seed(&state.koe, from: state, at: at(2026, 12, 2, 9))
        #expect(state.koe.memory.contains { $0.key.hasPrefix("seed.import.") })
        state.aboutYou = nil
        KoeSeeding.seed(&state.koe, from: state, at: at(2026, 12, 2, 10))
        #expect(!state.koe.memory.contains { $0.key.hasPrefix("seed.import.") })
    }

    @Test("A fight started in settings answers the next-boss question")
    func nextBossFromSettings() {
        var state = started()
        state.koe.awaitingNextBoss = true
        GameRules.start(&state.koe.game, title: "Ship the landing page", today: day(2026, 12, 3), calendar: utc)
        #expect(!KoeRuntime.intercept("Email 3 clients tomorrow", in: &state, at: at(2026, 12, 3, 9), calendar: utc))
        #expect(state.koe.game.boss?.title == "Ship the landing page")
    }

    @Test("A cached rewrite is dropped once its draft changes")
    func staleRewrite() {
        var state = started()
        guard let schedule = KoeContext.pendingRewrites(in: state, from: at(2026, 12, 2, 8), calendar: utc).first else {
            Issue.record("Nothing pending")
            return
        }
        state.koe.rewrites[schedule.id] = "Reworded"
        state.koe.rewriteSources[schedule.id] = schedule.text
        let fresh = KoeClock.schedules(for: day(2026, 12, 2), in: state, calendar: utc).first { $0.id == schedule.id }
        #expect(fresh?.text == "Reworded")
        #expect(!KoeContext.pendingRewrites(in: state, from: at(2026, 12, 2, 8), calendar: utc).contains { $0.id == schedule.id })
        state.koe.rewriteSources[schedule.id] = "An older draft"
        let stale = KoeClock.schedules(for: day(2026, 12, 2), in: state, calendar: utc).first { $0.id == schedule.id }
        #expect(stale?.text == schedule.text)
        #expect(KoeContext.pendingRewrites(in: state, from: at(2026, 12, 2, 8), calendar: utc).contains { $0.id == schedule.id })
    }

    @Test("A boss fight's end stays on the lock screen after the day's budget is spent")
    func bossOverOutsideBudget() {
        var state = started()
        state.koe.policy.dailyBudget = 1
        state.koe.game.boss = BossFight(title: "First client", startsOn: day(2026, 11, 2), endsOn: day(2026, 12, 2))
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 18), calendar: utc)
        let plan = KoePlan.upcoming(for: state, from: at(2026, 12, 2, 18, 1), calendar: utc)
        #expect(plan.contains {
            if case .bossOver = $0.task {
                true
            } else {
                false
            }
        })
    }

    @Test("A corrected seed memory stays gone once forgotten")
    func forgetCorrectedSeed() {
        var state = started()
        state.direction = Direction(vision: "My own studio", antiVision: "A desk job", yearGoal: "10 clients", currentFocus: "")
        KoeSeeding.seed(&state.koe, from: state, at: at(2026, 12, 2, 9))
        guard let entry = state.koe.memory.first(where: { $0.source == .seed }) else {
            Issue.record("No seed memory")
            return
        }
        state.koe.correct(entry.id, text: "Something truer", at: at(2026, 12, 2, 10))
        state.koe.forget(entry.id)
        KoeSeeding.seed(&state.koe, from: state, at: at(2026, 12, 2, 11))
        #expect(!state.koe.memory.contains { $0.key == entry.key })
    }

    @Test("Two quiet days: one message quoting the stakes, then Koe backs off")
    func silence() {
        var state = started()
        state.koe.game.stakes = "A desk job I resent"
        state.koe.lastUserActivity = at(2026, 11, 30, 15)
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 11), calendar: utc)
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 3, 11), calendar: utc)
        #expect(state.thread.count { $0.text.hasPrefix("Two quiet days") } == 1)
        #expect(state.thread.contains { $0.text.contains("\"A desk job I resent\"") })
    }

    @Test("A reason after Tomorrow is remembered and Koe books its own follow-up")
    func selfScheduling() {
        let write = daily("Write", since: day(2026, 12, 1), doneOn: day(2026, 12, 1))
        var state = started([write])
        KoeRuntime.afterReason("too tired", for: write.id, in: &state, at: at(2026, 12, 2, 20), calendar: utc)
        #expect(state.koe.memory.contains { $0.key == "reason.\(write.id)" })
        let followUp = state.koe.schedules.first
        #expect(followUp?.origin == .agent)
        #expect(followUp?.fireAt == at(2026, 12, 3, 8, 30))
        #expect(followUp?.text.contains("too tired") == true)
        // It never leaves the phone.
        let snapshot = KoeCloudSnapshot.make(for: state, deviceToken: "t", environment: "sandbox", from: at(2026, 12, 2, 21), calendar: utc)
        #expect(!snapshot.items.contains { $0.body.contains("tired") })
        let plan = NotificationPlanner.plan(for: state, from: at(2026, 12, 2, 21), calendar: utc, koeFromServer: true)
        #expect(plan.contains { $0.id == followUp?.id })
        #expect(!plan.contains { $0.id.hasPrefix("interrupt-") })
    }

    @Test("Only Claude's egress-safe rewrites reach the server; on-device ones stay on the phone")
    func cloudRewrites() {
        var state = started()
        let ids = KoePlan.upcoming(for: state, from: at(2026, 12, 2, 8), calendar: utc).map(\.id)
        guard ids.count >= 2 else {
            Issue.record("Need two upcoming messages")
            return
        }
        let drafts = KoePlan.upcoming(for: state, from: at(2026, 12, 2, 8), calendar: utc)
        state.koe.rewrites = [ids[0]: "From memory: private", ids[1]: "From Claude"]
        state.koe.rewriteSources = [ids[0]: drafts[0].text, ids[1]: drafts[1].text]
        state.koe.cloudSafeRewrites = [ids[1]]
        let snapshot = KoeCloudSnapshot.make(for: state, deviceToken: "t", environment: "sandbox", from: at(2026, 12, 2, 8), calendar: utc)
        #expect(!snapshot.items.contains { $0.body.contains("private") })
        #expect(snapshot.items.contains { $0.body == "From Claude" })
    }

    @Test("A message pushed past midnight by quiet hours stays planned the next morning")
    func deferredPastMidnight() {
        var state = started()
        state.koe.policy.quietStart = TimeOfDay(hour: 18)
        state.koe.game.rules = [Rule(text: "No phone after dinner", checkAt: TimeOfDay(hour: 21))]
        let plan = KoePlan.upcoming(for: state, from: at(2026, 12, 3, 6), calendar: utc)
        #expect(plan.contains { $0.id.hasPrefix("rule-") && $0.id.hasSuffix(day(2026, 12, 2).id) })
    }

    @Test("An alert the thread already showed stays with the server until its window passes")
    func pendingAlertsKept() {
        var state = started()
        guard let interrupt = KoeClock.schedules(for: day(2026, 12, 2), in: state, calendar: utc).first(where: \.isInterrupt) else {
            Issue.record("No interrupt")
            return
        }
        let due = KoeCloudSnapshot.Item(id: interrupt.id, fireAt: interrupt.fireAt, title: "Interrupt", body: interrupt.text)
        let old = KoeCloudSnapshot.Item(id: "interrupt-y", fireAt: interrupt.fireAt - 3 * 3600, title: "Interrupt", body: "Old")
        let previous = KoeCloudSnapshot(
            deviceToken: "t", environment: "sandbox", timeZone: "UTC", paused: false, quietStart: 22, quietEnd: 7, items: [due, old]
        )
        let soon = interrupt.fireAt + 60
        let next = KoeCloudSnapshot.make(for: state, deviceToken: "t", environment: "sandbox", from: soon, calendar: utc, keeping: previous)
        #expect(next.items.contains(due))
        #expect(!next.items.contains(old))
        // Turning interrupts off takes the alert back.
        state.koe.policy.interruptsPerDay = 0
        let off = KoeCloudSnapshot.make(for: state, deviceToken: "t", environment: "sandbox", from: soon, calendar: utc, keeping: previous)
        #expect(!off.items.contains(due))
    }
}

@Suite("Koe: memory, traces and dreaming")
struct KoeMemoryTests {
    @Test("An answer on record isn't erased by a later open; idle runs don't crowd out sends")
    func tracesKeepEvidence() {
        var agent = KoeAgentState()
        var sent = RunTrace(at: at(2026, 12, 2, 10), trigger: .tick)
        sent.sentAt = sent.at
        sent.kinds = ["interrupt"]
        agent.traces = [sent]
        agent.lastUserActivity = at(2026, 12, 2, 11)
        agent.noteActivity(at: at(2026, 12, 2, 18))
        #expect(agent.traces.first?.outcome == .engaged)

        for minute in 0 ..< KoeTraces.keep + 5 {
            agent.traces.append(RunTrace(at: at(2026, 12, 2, 12) + Double(minute) * 60, trigger: .tick, steps: ["Held \(minute)"]))
        }
        KoeTraces.trim(&agent)
        #expect(agent.traces.count == KoeTraces.keep)
        #expect(agent.traces.contains { $0.id == sent.id })
    }

    @Test("A correction is never overwritten; a forgotten seed isn't re-seeded")
    func curation() {
        var agent = KoeAgentState()
        agent.remember("Writes at night", key: "habit", scope: .user, source: .feedback, at: at(2026, 12, 1))
        agent.remember("Writes in the morning", key: "habit", scope: .user, source: .discovery, at: at(2026, 12, 2))
        #expect(agent.memory.first { $0.key == "habit" }?.text == "Writes at night")
        if let habit = agent.memory.first(where: { $0.key == "habit" }) {
            agent.forget(habit.id)
        }
        agent.remember("Writes in the morning", key: "habit", scope: .user, source: .discovery, at: at(2026, 12, 3))
        #expect(!agent.memory.contains { $0.key == "habit" })

        var state = started()
        state.direction.identity = "I am a builder."
        KoeSeeding.seed(&agent, from: state, at: at(2026, 12, 2))
        guard let seed = agent.memory.first(where: { $0.key == "seed.identity" }) else {
            Issue.record("Not seeded")
            return
        }
        agent.forget(seed.id)
        KoeSeeding.seed(&agent, from: state, at: at(2026, 12, 3))
        #expect(!agent.memory.contains { $0.key == "seed.identity" })
    }

    @Test("Outcomes attach later; ignored messages shrink the budget")
    func outcomes() {
        var agent = KoeAgentState()
        for hour in [10, 12, 14] {
            var trace = RunTrace(at: at(2026, 12, 1, hour), trigger: .tick)
            trace.sentAt = at(2026, 12, 1, hour)
            trace.kinds = ["interrupt"]
            agent.traces.append(trace)
        }
        var state = started()
        state.agentState = agent
        KoeRuntime.handle(.tick, in: &state, at: at(2026, 12, 2, 9), calendar: utc)
        #expect(state.koe.traces.prefix(3).allSatisfy { $0.outcome == .ignored })
        #expect(KoeTraces.ignoredInARow(state.koe) == 3)
        #expect(KoePolicy().budget(ignoredInARow: 3, onTrack: false) == 2)
        #expect(KoePolicy().budget(ignoredInARow: 6, onTrack: false) == 1)
    }

    @Test("Dreaming backs off after five ignored interrupts and prunes stale memory")
    func dreaming() {
        var state = started()
        for offset in 0 ..< 5 {
            var trace = RunTrace(at: at(2026, 12, 1, 10 + offset), trigger: .tick)
            trace.sentAt = trace.at
            trace.kinds = ["interrupt"]
            trace.outcome = .ignored
            state.koe.traces.append(trace)
        }
        state.koe.remember("Old thought", key: "old", scope: .user, source: .discovery, at: at(2026, 9, 1))
        state.koe.remember("Pinned", key: "pinned", scope: .user, source: .feedback, at: at(2026, 9, 1))
        KoeDreaming.dream(&state, at: at(2026, 12, 2, 4), calendar: utc)
        #expect(state.koe.interruptAdjustment == -1)
        #expect(!state.koe.memory.contains { $0.key == "old" })
        #expect(state.koe.memory.contains { $0.key == "pinned" })
        #expect(KoeClock.schedules(for: day(2026, 12, 3), in: state, calendar: utc).count(where: \.isInterrupt) == 1)
        // Dreaming again over the same traces never stops interrupts altogether.
        KoeDreaming.dream(&state, at: at(2026, 12, 3, 4), calendar: utc)
        #expect(KoeClock.schedules(for: day(2026, 12, 4), in: state, calendar: utc).count(where: \.isInterrupt) == 1)
    }
}

@Suite("Koe: notifications, harness and storage")
struct KoePlumbingTests {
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
