import Foundation

/// How far you've moved off autopilot since the day you started: every kept commitment is a point
/// up, every slip (a "Tomorrow", or a day that passed with it still open) a point down. Autopilot is
/// the flat line at zero. Drops ("not doing this") are a decision, not a slip, and don't count.
public struct Drift: Sendable, Equatable {
    public struct Day: Sendable, Equatable {
        public let day: DayKey
        public let kept: Int
        public let slipped: Int
        /// The running score at the end of this day.
        public let total: Int

        public var net: Int {
            kept - slipped
        }

        /// A day that moved you off autopilot: more kept than slipped.
        public var isOnTrack: Bool {
            kept > slipped
        }

        public var isSlip: Bool {
            slipped > kept
        }
    }

    /// Days the chart and pace look back at most.
    public static let maxDays = 366
    /// Days of recent history that set the projected pace.
    public static let paceWindow = 14

    public let startedOn: DayKey
    public let today: DayKey
    /// One entry per day, from `startedOn` (or `maxDays` back) to today.
    public let days: [Day]

    /// Points off autopilot right now.
    public var score: Int {
        days.last?.total ?? 0
    }

    /// Days on track in the last seven (today counts once something's kept).
    public var onTrackThisWeek: (on: Int, of: Int) {
        let recent = days.suffix(7)
        return (recent.count(where: \.isOnTrack), recent.count)
    }

    /// Average points a day over the last two weeks, for the dotted line ahead.
    public var pace: Double {
        let recent = days.suffix(Self.paceWindow)
        guard !recent.isEmpty else { return 0 }
        return Double(recent.reduce(0) { $0 + $1.net }) / Double(recent.count)
    }

    /// Where the score lands `ahead` days from now at the current pace.
    public func projected(daysAhead ahead: Int) -> Double {
        Double(score) + pace * Double(ahead)
    }

    /// The day you left autopilot: the reset (or the 60-second jump), else your first commitment.
    public static func startDay(of state: LifeState, calendar: Calendar = .current) -> DayKey? {
        let started = [state.reset?.finishedAt, state.commitments.map(\.createdAt).min()].compactMap(\.self).min()
        return started.map { DayKey($0, calendar: calendar) }
    }

    /// The drift up to `today`, or nil before there's anything to measure. The score counts every day
    /// since you started; only the last `maxDays` are kept for the chart.
    ///
    /// Counted straight from each commitment's history (no agenda rebuilds), so it stays fast with a
    /// long record. It matches `TwoFutures.on`: answers count whatever the status now, and a
    /// commitment finished or dropped later was still open on the days before it ended.
    public static func make(_ state: LifeState, today: DayKey, calendar: Calendar = .current) -> Self? {
        guard let start = startDay(of: state, calendar: calendar), start <= today else { return nil }
        var kept: [DayKey: Int] = [:]
        var slipped: [DayKey: Int] = [:]
        for commitment in state.commitments {
            let outcomes = outcomesByDay(commitment)
            for (day, outcome) in outcomes where day >= start && day <= today {
                switch outcome {
                case .done: kept[day, default: 0] += 1
                case .notToday: slipped[day, default: 0] += 1
                case .dropped: break
                }
            }
            // Days that passed with it still open. Today's open ones aren't missed yet.
            let ended = endDay(commitment, calendar: calendar)
            var day = max(Agenda.firstAskDay(commitment, calendar: calendar), start)
            while day < today, ended.map({ day < $0 }) ?? true {
                if isOpen(commitment, on: day, outcomes: outcomes, calendar: calendar) {
                    slipped[day, default: 0] += 1
                }
                day = day.adding(days: 1, calendar: calendar)
            }
        }
        let earliest = today.adding(days: -(maxDays - 1), calendar: calendar)
        var cursor = start
        var total = 0
        var days: [Day] = []
        while cursor <= today {
            let dayKept = kept[cursor] ?? 0
            let daySlipped = slipped[cursor] ?? 0
            total += dayKept - daySlipped
            if cursor >= earliest {
                days.append(Day(day: cursor, kept: dayKept, slipped: daySlipped, total: total))
            }
            cursor = cursor.adding(days: 1, calendar: calendar)
        }
        return Self(startedOn: start, today: today, days: days)
    }

    /// Commitments that were due on a past `day` and went unanswered: the slips the chart counts.
    public static func missed(on day: DayKey, in state: LifeState, calendar: Calendar = .current) -> [Commitment] {
        state.commitments.filter { commitment in
            guard Agenda.firstAskDay(commitment, calendar: calendar) <= day else { return false }
            if let ended = endDay(commitment, calendar: calendar), ended <= day {
                return false
            }
            return isOpen(commitment, on: day, outcomes: outcomesByDay(commitment), calendar: calendar)
        }
        .sorted { $0.checkInTime < $1.checkInTime }
    }

    /// The last answer per day (a later answer that day replaces an earlier one).
    private static func outcomesByDay(_ commitment: Commitment) -> [DayKey: Outcome] {
        var outcomes: [DayKey: Outcome] = [:]
        for entry in commitment.history {
            outcomes[entry.day] = entry.outcome
        }
        return outcomes
    }

    /// The day a finished or dropped commitment stopped being asked about (its last answer, or
    /// when it ended, whichever is later); nil while it's active.
    private static func endDay(_ commitment: Commitment, calendar: Calendar) -> DayKey? {
        guard commitment.status != .active else { return nil }
        let lastAnswer = commitment.history.map(\.day).max()
        return [lastAnswer, commitment.endedAt.map { DayKey($0, calendar: calendar) }].compactMap(\.self).max()
    }

    /// Due that day (or pushed there with "Tomorrow") and not answered.
    private static func isOpen(_ commitment: Commitment, on day: DayKey, outcomes: [DayKey: Outcome], calendar: Calendar) -> Bool {
        guard outcomes[day] == nil else { return false }
        return commitment.schedule.isDue(on: day, calendar: calendar)
            || outcomes[day.adding(days: -1, calendar: calendar)] == .notToday
    }
}

public extension CoachEngine {
    /// "What should I do now?": the one open thing for today. A boss-fight quest first, then anything
    /// overdue, then whatever's due soonest. Nil when nothing's left today.
    static func nextMove(in state: LifeState, at now: Date, calendar: Calendar = .current) -> Agenda.Item? {
        let open = Agenda.open(for: DayKey(now, calendar: calendar), in: state, calendar: calendar)
        let boss = state.koe.game.boss
        return open.min { lhs, rhs in
            let lhsQuest = GameRules.serves(lhs.commitment, boss)
            let rhsQuest = GameRules.serves(rhs.commitment, boss)
            if lhsQuest != rhsQuest {
                return lhsQuest
            }
            if lhs.isOverdue != rhs.isOverdue {
                return lhs.isOverdue
            }
            return lhs.commitment.checkInTime < rhs.commitment.checkInTime
        }
    }

    /// Koe's short answer to "What should I do now?".
    static func nextMoveReply(in state: LifeState, at now: Date, calendar: Calendar = .current) -> String {
        guard let item = nextMove(in: state, at: now, calendar: calendar) else {
            return "Nothing left today. Rest, or tell me one thing for tomorrow."
        }
        if GameRules.serves(item.commitment, state.koe.game.boss) {
            return "\(item.commitment.shortTitle). It moves the boss fight."
        }
        return "\(item.commitment.shortTitle). Start now."
    }

    /// Records the question and Koe's answer in the thread.
    static func askNextMove(in state: inout LifeState, at now: Date, calendar: Calendar = .current) {
        state.thread.append(ThreadMessage(at: now, author: .user, text: "What should I do now?"))
        state.thread.append(ThreadMessage(at: now, author: .coach, text: nextMoveReply(in: state, at: now, calendar: calendar)))
        state.koe.noteActivity(at: now)
    }
}

public extension GameRules {
    /// Days of the fight so far (through `today`) with at least one quest done, out of days elapsed.
    static func daysHit(
        _ boss: BossFight, in state: LifeState, through today: DayKey, calendar: Calendar = .current
    ) -> (hit: Int, elapsed: Int) {
        let last = min(today, boss.endsOn)
        guard boss.startsOn <= last else { return (0, 0) }
        var hitDays = Set<DayKey>()
        for commitment in state.commitments where serves(commitment, boss) {
            for entry in commitment.history where entry.outcome == .done && entry.day >= boss.startsOn && entry.day <= last {
                hitDays.insert(entry.day)
            }
        }
        let start = calendar.startOfDay(for: boss.startsOn.date(calendar: calendar))
        let end = calendar.startOfDay(for: last.date(calendar: calendar))
        let elapsed = (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1
        return (hitDays.count, elapsed)
    }
}
