import Foundation

/// Something Koe will do at a time. Developer schedules come from the clock (interrupts, the
/// Sunday review, month end, rule checks, the silence check); agent schedules are ones Koe set itself.
public struct AgentSchedule: Codable, Sendable, Equatable, Identifiable {
    public enum Origin: String, Codable, Sendable { case developer, agent }

    public enum Job: Codable, Sendable, Equatable {
        case interrupt(promptID: String)
        case weeklyReview
        case bossOver
        case silenceCheck
        case ruleCheck(ruleID: UUID)
        /// Koe following up on something it decided to come back to.
        case followUp(commitmentID: UUID?)
    }

    /// Stable key, e.g. "interrupt-2026-12-08-0". Also the notification id.
    public var id: String
    public var task: Job
    public var fireAt: Date
    public var origin: Origin
    public var text: String
    /// Why Koe scheduled it (agent schedules), for the activity log.
    public var reason: String

    public init(id: String, task: Job, fireAt: Date, origin: Origin, text: String, reason: String = "") {
        self.id = id
        self.task = task
        self.fireAt = fireAt
        self.origin = origin
        self.text = text
        self.reason = reason
    }

    /// Interrupts and reviews ask for reflection; the thread shows them as Koe's questions.
    public var isInterrupt: Bool {
        if case .interrupt = task {
            return true
        }
        return false
    }
}

/// The developer schedule: what Koe does on the clock, day by day. Deterministic for a given
/// state and day, so the notification plan and the thread always agree.
public enum KoeClock {
    /// Earliest and latest hour for interrupts, inside waking hours.
    static let interruptWindow = 10 ..< 20

    public static func schedules(for day: DayKey, in state: LifeState, calendar: Calendar) -> [AgentSchedule] {
        let koe = state.koe
        guard state.hasStarted, !koe.policy.paused else { return [] }
        var result: [AgentSchedule] = []
        if koe.isEnabled(.interrupts) {
            result += interrupts(for: day, in: state, calendar: calendar)
        }
        if koe.isEnabled(.bossReview), let review = weeklyReview(for: day, in: state, calendar: calendar) {
            result.append(review)
        }
        if koe.isEnabled(.bossOver), let boss = koe.game.boss, boss.result == nil, boss.endsOn == day {
            result.append(AgentSchedule(
                id: "boss-over-\(boss.id)", task: .bossOver, fireAt: TimeOfDay(hour: 19).on(day, calendar: calendar),
                origin: .developer, text: KoeVoice.bossOver(boss, in: state)
            ))
        }
        if koe.isEnabled(.rules) {
            for rule in koe.game.rules {
                guard let time = rule.checkAt else { continue }
                result.append(AgentSchedule(
                    id: "rule-\(rule.id)-\(day.id)", task: .ruleCheck(ruleID: rule.id), fireAt: time.on(day, calendar: calendar),
                    origin: .developer, text: KoeVoice.ruleCheck(rule)
                ))
            }
        }
        if koe.isEnabled(.silence), let silence = silenceCheck(in: state, calendar: calendar),
           DayKey(silence.fireAt, calendar: calendar) == day
        {
            result.append(silence)
        }
        result += koe.schedules.filter { schedule in
            // A follow-up about a commitment that's since been done or dropped has nothing to ask.
            if case let .followUp(id?) = schedule.task, state.commitment(id)?.status != .active {
                return false
            }
            return DayKey(schedule.fireAt, calendar: calendar) == day
        }
        return result.map { schedule in
            var schedule = schedule
            schedule.fireAt = outsideQuietHours(schedule.fireAt, policy: koe.policy, calendar: calendar)
            if let rewrite = koe.rewrites[schedule.id], koe.rewriteSources[schedule.id] == schedule.text {
                schedule.text = rewrite
            }
            return schedule
        }.sorted { $0.fireAt < $1.fireAt }
    }

    /// 1–3 interrupts at unpredictable but repeatable times, rotating the article's questions.
    static func interrupts(for day: DayKey, in state: LifeState, calendar: Calendar) -> [AgentSchedule] {
        let koe = state.koe
        // On reset day the reset's own interrupts run instead.
        if let reset = state.reset, reset.phase == .day, reset.setAsideAt == nil {
            return []
        }
        // Backing off never goes below one a day: an interrupt is how Koe learns it may send more.
        let wanted = koe.policy.interruptsPerDay
        let count = wanted == 0 ? 0 : min(max(wanted + koe.interruptAdjustment, 1), 3)
        guard count > 0 else { return [] }
        var random = SeededRandom(seed: UInt64(day.year * 10000 + day.month * 100 + day.day))
        let hours = interruptHours(count: count, preferred: koe.preferredHours, random: &random)
        let prompts = KoeVoice.interruptPrompts
        let ordinal = day.year * 372 + day.month * 31 + day.day
        return hours.enumerated().map { index, hour in
            let minute = Int(random.next() % 60)
            let prompt = prompts[(ordinal * 3 + index) % prompts.count]
            return AgentSchedule(
                id: "interrupt-\(day.id)-\(index)", task: .interrupt(promptID: prompt.id),
                fireAt: TimeOfDay(hour: hour, minute: minute).on(day, calendar: calendar), origin: .developer,
                text: KoeVoice.interrupt(prompt, game: koe.game, direction: state.direction)
            )
        }
    }

    /// Distinct hours in the window, leaning toward hours when the person tends to answer.
    static func interruptHours(count: Int, preferred: [Int], random: inout SeededRandom) -> [Int] {
        var pool = Array(interruptWindow)
        // Preferred hours are listed twice, so they're twice as likely.
        pool += preferred.filter { interruptWindow.contains($0) }
        var chosen: [Int] = []
        while chosen.count < count, !pool.isEmpty {
            let hour = pool[Int(random.next() % UInt64(pool.count))]
            pool.removeAll { $0 == hour }
            // Keep at least two hours between interrupts so they don't land together.
            if chosen.allSatisfy({ abs($0 - hour) >= 2 }) {
                chosen.append(hour)
            }
        }
        return chosen.sorted()
    }

    /// Sundays at 6 PM while a boss fight is on.
    static func weeklyReview(for day: DayKey, in state: LifeState, calendar: Calendar) -> AgentSchedule? {
        guard let boss = state.koe.game.boss, boss.result == nil, day >= boss.startsOn, day < boss.endsOn,
              calendar.component(.weekday, from: day.date(calendar: calendar)) == 1 else { return nil }
        return AgentSchedule(
            // The fight's id is part of it, so a replaced fight's review is a different message.
            id: "review-\(boss.id)-\(day.id)", task: .weeklyReview, fireAt: TimeOfDay(hour: 18).on(day, calendar: calendar),
            origin: .developer, text: KoeVoice.weeklyReview(boss, in: state, today: day, calendar: calendar)
        )
    }

    /// Two days after the last thing the person did, at 10 AM. Any activity moves it, so it only
    /// fires if they really went quiet. One per quiet stretch.
    static func silenceCheck(in state: LifeState, calendar: Calendar) -> AgentSchedule? {
        guard let last = state.koe.lastUserActivity else { return nil }
        let lastDay = DayKey(last, calendar: calendar)
        guard !state.koe.signalsSent.contains("silence|\(lastDay.id)") else { return nil }
        let day = lastDay.adding(days: 2, calendar: calendar)
        return AgentSchedule(
            id: "silence-\(lastDay.id)", task: .silenceCheck, fireAt: TimeOfDay(hour: 10).on(day, calendar: calendar),
            origin: .developer, text: KoeVoice.silence(state.koe.game, direction: state.direction)
        )
    }

    /// Moves a time out of quiet hours to the end of them.
    static func outsideQuietHours(_ date: Date, policy: KoePolicy, calendar: Calendar) -> Date {
        guard policy.isQuiet(date, calendar: calendar) else { return date }
        var day = DayKey(date, calendar: calendar)
        if policy.quietEnd.on(day, calendar: calendar) <= date {
            day = day.adding(days: 1, calendar: calendar)
        }
        return policy.quietEnd.on(day, calendar: calendar)
    }
}

/// SplitMix64: a tiny repeatable generator, so a day's interrupt times are the same on every run
/// (and the same in the notification plan and the thread). `Hasher` is seeded per launch, so it can't be used.
public struct SeededRandom: Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
