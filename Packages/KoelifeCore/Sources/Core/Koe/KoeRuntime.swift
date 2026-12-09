import Foundation

/// Koe's runtime: every trigger becomes an event in a saved inbox, and each run brings the coach up
/// to date, delivers what's due, runs the heartbeat checklist within the policy, dreams once a night
/// and writes a trace. Pure and deterministic, so the whole agent is testable without a model.
public enum KoeRuntime {
    /// How late a scheduled message can still be delivered into the thread.
    static let deliveryWindow: TimeInterval = 36 * 3600

    /// Saves a run request. Call `drain` to process it (in the same change, or after saving first
    /// when the run might be cut off, like a background refresh).
    public static func enqueue(_ trigger: KoeTrigger, in state: inout LifeState, at now: Date) {
        // Ticks and heartbeats collapse: one waiting is enough.
        if !trigger.isInteractive, state.koe.inbox.contains(where: { $0.trigger == trigger }) {
            return
        }
        state.koe.inbox.append(KoeEvent(trigger: trigger, at: now))
    }

    /// Processes waiting events, interactive ones first. An event leaves the inbox only once its run is done.
    public static func drain(_ state: inout LifeState, at now: Date, calendar: Calendar = .current) {
        let order = state.koe.inbox.sorted { ($0.trigger.priority, $0.at) < ($1.trigger.priority, $1.at) }
        for event in order {
            run(event, in: &state, at: now, calendar: calendar)
            state.koe.inbox.removeAll { $0.id == event.id }
        }
    }

    /// Enqueue and drain in one step.
    public static func handle(_ trigger: KoeTrigger, in state: inout LifeState, at now: Date, calendar: Calendar = .current) {
        enqueue(trigger, in: &state, at: now)
        drain(&state, at: now, calendar: calendar)
    }

    static func run(_ event: KoeEvent, in state: inout LifeState, at now: Date, calendar: Calendar) {
        var trace = RunTrace(at: now, trigger: event.trigger)
        if event.trigger.isInteractive {
            state.koe.noteActivity(at: event.at)
        }
        guard state.hasStarted else { return }
        let today = DayKey(now, calendar: calendar)
        GameRules.seed(&state.koe.game, from: state.direction, today: today, calendar: calendar)
        KoeSeeding.seed(&state.koe, from: state, at: now)
        KoeTraces.attachOutcomes(&state.koe, now: now)
        CoachEngine.refresh(&state, at: now, calendar: calendar)

        if state.koe.policy.paused {
            trace.steps.append("Paused: sent nothing")
        } else {
            let budget = todaysBudget(state, today: today, calendar: calendar)
            deliverDue(&state, at: now, calendar: calendar, trace: &trace, budget: budget)
            let context = KoeSignals.Context(now: now, today: today, calendar: calendar)
            KoeSignals.run(&state, context, trace: &trace, budget: budget)
        }
        if state.koe.lastDream != today, calendar.component(.hour, from: now) >= 3 {
            KoeDreaming.dream(&state, at: now, calendar: calendar)
            trace.steps.append("Dreamed: curated memory and learned from yesterday")
        }
        // A run that sent nothing and only repeats the last one (a held budget, every tick) adds no trace.
        let repeats = trace.sentAt == nil && state.koe.traces.last.map { $0.sentAt == nil && $0.steps == trace.steps } == true
        if !trace.steps.isEmpty, !repeats {
            state.koe.traces.append(trace)
            KoeTraces.trim(&state.koe)
        }
    }

    /// The day's proactive budget after backing off.
    public static func todaysBudget(_ state: LifeState, today: DayKey, calendar: Calendar) -> Int {
        let week = TwoFutures.week(ending: today, in: state, calendar: calendar)
        let onTrack = week.forVision >= 4 && week.forAntiVision == 0
        return state.koe.policy.budget(ignoredInARow: KoeTraces.ignoredInARow(state.koe), onTrack: onTrack)
    }

    /// Delivers clock and self-scheduled messages whose time has passed (yesterday's too, if the
    /// app wasn't opened), once each, within the budget.
    static func deliverDue(_ state: inout LifeState, at now: Date, calendar: Calendar, trace: inout RunTrace, budget: Int) {
        let today = DayKey(now, calendar: calendar)
        let days = [today.adding(days: -1, calendar: calendar), today]
        let due = days.flatMap { KoeClock.schedules(for: $0, in: state, calendar: calendar) }
            .filter { $0.fireAt <= now && $0.fireAt > now - deliveryWindow && !state.koe.delivered.contains($0.id) }
            // A question about the moment goes stale: yesterday's interrupts and rule checks aren't replayed.
            .filter { !isMomentary($0.task) || DayKey($0.fireAt, calendar: calendar) == today }
        for schedule in due {
            state.koe.delivered.insert(schedule.id)
            state.koe.schedules.removeAll { $0.id == schedule.id }
            // The boss fight's end is a proposal the heartbeat makes, so it isn't said twice.
            if case .bossOver = schedule.task {
                continue
            }
            if case .silenceCheck = schedule.task, let last = state.koe.lastUserActivity {
                state.koe.signalsSent.insert("silence|\(DayKey(last, calendar: calendar).id)")
            }
            guard state.koe.sent(on: today) < budget else {
                trace.steps.append("Skipped \(schedule.id): over today's budget")
                continue
            }
            var kind = ThreadMessage.Kind.text
            if case let .interrupt(promptID) = schedule.task {
                kind = .interrupt(promptID: promptID)
            }
            let message = ThreadMessage(at: schedule.fireAt, author: .coach, text: schedule.text, kind: kind)
            state.thread.append(message)
            var step = "Delivered \(label(schedule.task))"
            if !schedule.reason.isEmpty {
                step += " (\(schedule.reason))"
            }
            recordSend(
                KoeSignals.Sent(kind: label(schedule.task), messageID: message.id, step: step),
                in: &state,
                trace: &trace,
                today: today
            )
            trace.sentAt = min(trace.sentAt ?? schedule.fireAt, schedule.fireAt)
        }
        // Forget delivered keys older than a few days so the set stays small.
        let cutoff = today.adding(days: -4, calendar: calendar).id
        state.koe.delivered = state.koe.delivered.filter { key in
            guard let match = key.range(of: #"\d{4}-\d{2}-\d{2}"#, options: .regularExpression) else { return true }
            return String(key[match]) >= cutoff
        }
    }

    static func isMomentary(_ task: AgentSchedule.Job) -> Bool {
        switch task {
        case .interrupt, .ruleCheck: true
        default: false
        }
    }

    static func recordSend(_ sent: KoeSignals.Sent, in state: inout LifeState, trace: inout RunTrace, today: DayKey) {
        state.koe.countSend(on: today)
        trace.sent.append(sent.messageID)
        trace.kinds.append(sent.kind)
        trace.steps.append(sent.step)
        if trace.sentAt == nil {
            trace.sentAt = state.thread.last { $0.id == sent.messageID }?.at
        }
    }

    /// A short name for the job: the skill it loads and the kind recorded in traces.
    public static func label(_ task: AgentSchedule.Job) -> String {
        switch task {
        case .interrupt: "interrupt"
        case .weeklyReview: "weeklyReview"
        case .bossOver: "bossOver"
        case .silenceCheck: "silence"
        case .ruleCheck: "rule"
        case .followUp: "followUp"
        }
    }
}

// MARK: Tools Koe can use

public extension KoeRuntime {
    /// The self-scheduling tool: Koe books its own next run, if the policy allows it. The draft's
    /// id is replaced; its time moves out of quiet hours.
    @discardableResult
    static func scheduleSelf(_ draft: AgentSchedule, in state: inout LifeState, calendar: Calendar) -> Bool {
        guard state.koe.policy.allows(.scheduleSelf) else { return false }
        var schedule = draft
        schedule.origin = .agent
        schedule.fireAt = KoeClock.outsideQuietHours(draft.fireAt, policy: state.koe.policy, calendar: calendar)
        schedule.id = "agent-\(DayKey(schedule.fireAt, calendar: calendar).id)-\(UUID().uuidString.prefix(8))"
        state.koe.schedules.append(schedule)
        // Keep the list short: drop anything long past.
        state.koe.schedules.removeAll { $0.fireAt < draft.fireAt - deliveryWindow * 2 }
        return true
    }

    /// After a "Tomorrow" and its reason: remember the reason and come back to it next morning.
    static func afterReason(_ reason: String, for commitmentID: UUID, in state: inout LifeState, at now: Date, calendar: Calendar) {
        guard let commitment = state.commitment(commitmentID), !reason.isBlank else { return }
        state.koe.remember(
            "When \"\(commitment.title)\" slips: \(reason.trimmed)",
            key: "reason.\(commitmentID)",
            scope: .user,
            source: .discovery,
            at: now
        )
        let tomorrow = DayKey(now, calendar: calendar).adding(days: 1, calendar: calendar)
        let briefing = state.settings.morningBriefing.on(tomorrow, calendar: calendar)
        let reasonLabel = reason.count > 40 ? "something" : reason.trimmed
        let draft = AgentSchedule(
            id: "", task: .followUp(commitmentID: commitmentID), fireAt: briefing.addingTimeInterval(30 * 60), origin: .agent,
            text: KoeVoice.followUp(on: commitment, reason: reason), reason: "you said \(reasonLabel) got in the way"
        )
        scheduleSelf(draft, in: &state, calendar: calendar)
    }

    /// Lets Koe take what the person typed when it's waiting on something of its own (a smaller
    /// version, the next boss fight, an answer to an interrupt). Returns true if it was handled.
    static func intercept(_ text: String, in state: inout LifeState, at now: Date, calendar: Calendar) -> Bool {
        let text = text.trimmed
        guard !text.isEmpty, state.pendingReasonFor == nil else { return false }
        if let id = state.koe.awaitingShrinkFor {
            state.koe.awaitingShrinkFor = nil
            guard state.commitment(id)?.status == .active else { return false }
            state.thread.append(ThreadMessage(at: now, author: .user, text: text))
            let old = state.commitment(id)?.title ?? ""
            state.update(id) { $0.title = text }
            state.koe.remember("Shrank \"\(old)\" to \"\(text)\"", key: "shrink.\(id)", scope: .agent, source: .outcome, at: now)
            KoeSignals.say("Smaller it is: \"\(text)\". Same time, same question. A small yes still counts.", in: &state, at: now)
            return true
        }
        // Only while no fight is running: one started in settings meanwhile answers the question.
        if state.koe.awaitingNextBoss, state.koe.game.boss != nil {
            state.koe.awaitingNextBoss = false
        }
        if state.koe.awaitingNextBoss {
            state.koe.awaitingNextBoss = false
            state.thread.append(ThreadMessage(at: now, author: .user, text: text))
            let today = DayKey(now, calendar: calendar)
            GameRules.start(&state.koe.game, title: text, today: today, calendar: calendar)
            let ends = state.koe.game.boss
                .map { "It ends \(Schedule.once(due: $0.endsOn).label.lowercasedFirst.replacingOccurrences(of: "by ", with: ""))" } ?? ""
            KoeSignals.say("New boss fight: \"\(text)\". \(ends). Tell me the first quest and when you'll do it.", in: &state, at: now)
            return true
        }
        if let last = state.thread.last(where: { $0.author == .coach }), case .interrupt = last.kind,
           now.timeIntervalSince(last.at) < 3 * 3600, CommitmentParser(calendar: calendar).parse(
               text,
               today: DayKey(now, calendar: calendar)
           ).isEmpty
        {
            state.thread.append(ThreadMessage(at: now, author: .user, text: text))
            state.koe.remember(text, key: "interrupt.\(DayKey(now, calendar: calendar).id)", scope: .user, source: .discovery, at: now)
            KoeSignals.say("Noted. Noticing is the pattern break. If there's something to do about it, tell me when.", in: &state, at: now)
            return true
        }
        return false
    }

    /// The person answered a proposal. Returns true when the app should open the full reset.
    @discardableResult
    static func decide(_ approvalID: UUID, option: Int, in state: inout LifeState, at now: Date, calendar: Calendar) -> Bool {
        guard let index = state.koe.approvals.firstIndex(where: { $0.id == approvalID }), state.koe.approvals[index].answer == nil else {
            return false
        }
        let approval = state.koe.approvals[index]
        guard approval.options.indices.contains(option) else { return false }
        state.koe.approvals[index].answer = option
        state.thread.append(ThreadMessage(at: now, author: .user, text: approval.options[option]))
        state.koe.noteActivity(at: now)
        switch approval.kind {
        case let .shrink(id):
            decideShrink(id, option: option, in: &state, at: now, calendar: calendar)
        case let .bossOver(bossID):
            // An old card can outlive its fight: never let it end the one running now.
            guard state.koe.game.boss?.id == bossID else {
                KoeSignals.say("That fight is already behind you.", in: &state, at: now)
                return false
            }
            GameRules.end(&state.koe.game, result: option == 0 ? .won : .lost)
            state.koe.awaitingNextBoss = true
            let line = option == 0 ? "That's a vote for who you said you're becoming." : "Lost fights teach the most. What did this one teach you?"
            KoeSignals.say("\(line) Name the next boss fight: one project for the next month.", in: &state, at: now)
        case .redoReset:
            KoeSignals.say(option == 0 ? "Good. Opening the reset." : "Okay. I'll ask again if the drift keeps up.", in: &state, at: now)
            return option == 0
        }
        return false
    }

    private static func decideShrink(_ id: UUID, option: Int, in state: inout LifeState, at now: Date, calendar: Calendar) {
        switch option {
        case 0:
            state.koe.awaitingShrinkFor = id
            KoeSignals.say("What's the smallest version you'd actually do tomorrow?", in: &state, at: now)
        case 1:
            CoachEngine.answer(.dropped, commitmentID: id, day: DayKey(now, calendar: calendar), in: &state, at: now, calendar: calendar)
        default:
            KoeSignals.say("Keeping it as it is. Then tomorrow it gets done first.", in: &state, at: now)
        }
    }
}
