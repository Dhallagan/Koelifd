import Foundation

/// The heartbeat's checks: signals in what the person does (and doesn't do) that Koe acts on.
/// Each returns at most one message per key, so running the heartbeat often is safe.
enum KoeSignals {
    struct Context {
        let now: Date
        let today: DayKey
        let calendar: Calendar
    }

    /// Proposals wait on a decision only the person can make, so the budget never holds them back.
    static let proposals: Set<HeartbeatItem.Check> = [.bossOver, .shrink, .longDrift]

    /// Runs every enabled check, in order of importance. Plain messages stop at the budget.
    static func run(_ state: inout LifeState, _ context: Context, trace: inout RunTrace, budget: Int) {
        let checks: [(HeartbeatItem.Check, (inout LifeState, Context) -> Sent?)] = [
            (.bossOver, bossOver), (.shrink, shrink), (.hiddenGoal, hiddenGoal), (.longDrift, longDrift),
            (.offBoss, offBoss), (.strongWeek, strongWeek),
        ]
        for (check, act) in checks where state.koe.isEnabled(check) {
            guard proposals.contains(check) || state.koe.sent(on: context.today) < budget else {
                trace.steps.append("Budget of \(budget) reached: held back \(check.rawValue)")
                continue
            }
            if let sent = act(&state, context) {
                KoeRuntime.recordSend(sent, in: &state, trace: &trace, today: context.today)
            }
        }
    }

    struct Sent {
        let kind: String
        let messageID: UUID
        let step: String
    }

    // MARK: Checks

    static func hiddenGoal(_ state: inout LifeState, _ context: Context) -> Sent? {
        let items = Agenda.followUps(at: context.now, in: state, calendar: context.calendar)
        guard let item = items.first(where: { $0.missedInARow == 2 }) else { return nil }
        let key = "hidden|\(item.commitment.id)|\(context.today.id)"
        guard state.koe.signalsSent.insert(key).inserted else { return nil }
        let id = say(KoeVoice.hiddenGoal(item.commitment), in: &state, at: context.now)
        return Sent(kind: "hiddenGoal", messageID: id, step: "\"\(item.commitment.title)\" slipped twice: asked about the hidden goal")
    }

    static func shrink(_ state: inout LifeState, _ context: Context) -> Sent? {
        let items = Agenda.followUps(at: context.now, in: state, calendar: context.calendar)
        let open = Set(state.koe.approvals.filter { $0.answer == nil }.compactMap { approval -> UUID? in
            if case let .shrink(id) = approval.kind {
                return id
            }
            return nil
        })
        guard let item = items.first(where: { $0.missedInARow >= 3 && $0.missedInARow % 3 == 0 && !open.contains($0.commitment.id) })
        else { return nil }
        let key = "shrink|\(item.commitment.id)|\(context.today.id)"
        guard state.koe.signalsSent.insert(key).inserted else { return nil }
        let id = propose(
            .shrink(commitmentID: item.commitment.id),
            text: KoeVoice.shrink(item.commitment, misses: item.missedInARow),
            in: &state,
            at: context.now
        )
        return Sent(
            kind: "shrink",
            messageID: id,
            step: "\"\(item.commitment.title)\" slipped \(item.missedInARow) times: proposed shrinking it"
        )
    }

    static func offBoss(_ state: inout LifeState, _ context: Context) -> Sent? {
        guard let boss = state.koe.game.boss, boss.result == nil else { return nil }
        let hour = context.calendar.component(.hour, from: context.now)
        guard hour >= state.settings.morningBriefing.hour, hour < 15 else { return nil }
        let open = Agenda.open(for: context.today, in: state, calendar: context.calendar)
        guard !open.isEmpty, !open.contains(where: { GameRules.serves($0.commitment, boss) }),
              state.koe.signalsSent.insert("offboss|\(context.today.id)").inserted else { return nil }
        let id = say(KoeVoice.offBoss(boss), in: &state, at: context.now)
        return Sent(kind: "offBoss", messageID: id, step: "Nothing today moves the boss fight: flagged it")
    }

    static func strongWeek(_ state: inout LifeState, _ context: Context) -> Sent? {
        let week = TwoFutures.week(ending: context.today, in: state, calendar: context.calendar)
        guard week.forVision >= 5, week.forAntiVision == 0 else { return nil }
        let bucket = context.calendar.component(.weekOfYear, from: context.now)
        guard state.koe.signalsSent.insert("strong|\(context.today.year)|\(bucket)").inserted else { return nil }
        let id = say(KoeVoice.strongWeek(done: week.forVision), in: &state, at: context.now)
        return Sent(kind: "strongWeek", messageID: id, step: "\(week.forVision) for \(week.forVision) this week: offered a harder quest")
    }

    static func longDrift(_ state: inout LifeState, _ context: Context) -> Sent? {
        let fortnight = TwoFutures.week(ending: context.today, in: state, days: 14, calendar: context.calendar)
        guard fortnight.forAntiVision + fortnight.forVision >= 4, fortnight.forAntiVision > fortnight.forVision * 2 else { return nil }
        let days = Int(context.today.date(calendar: context.calendar).timeIntervalSince1970 / 86400)
        guard state.koe.signalsSent.insert("drift|\(days / 14)").inserted else { return nil }
        let id = propose(.redoReset, text: KoeVoice.longDrift(state.koe.game), in: &state, at: context.now)
        return Sent(kind: "longDrift", messageID: id, step: "Two weeks leaning the wrong way: suggested a new reset")
    }

    static func bossOver(_ state: inout LifeState, _ context: Context) -> Sent? {
        guard let boss = state.koe.game.boss, boss.result == nil else { return nil }
        let endsAt = TimeOfDay(hour: 19).on(boss.endsOn, calendar: context.calendar)
        guard context.now >= endsAt, state.koe.signalsSent.insert("bossover|\(boss.id)").inserted else { return nil }
        let id = propose(.bossOver(bossID: boss.id), text: KoeVoice.bossOver(boss, in: state), in: &state, at: context.now)
        return Sent(kind: "bossOver", messageID: id, step: "Boss fight \"\(boss.title)\" ended: asked how it went")
    }

    // MARK: Helpers

    @discardableResult
    static func say(_ text: String, in state: inout LifeState, at now: Date) -> UUID {
        let message = ThreadMessage(at: now, author: .coach, text: text)
        state.thread.append(message)
        return message.id
    }

    @discardableResult
    static func propose(_ kind: Approval.Kind, text: String, in state: inout LifeState, at now: Date) -> UUID {
        let approval = Approval(kind: kind, createdAt: now)
        state.koe.approvals.append(approval)
        let message = ThreadMessage(at: now, author: .coach, text: text, kind: .proposal(approvalID: approval.id))
        state.thread.append(message)
        return message.id
    }
}
