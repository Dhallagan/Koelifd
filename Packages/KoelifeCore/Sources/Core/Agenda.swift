import Foundation

/// Pure rules for what to ask about, when. The agent's "memory" of what you said you'd do.
public enum Agenda {
    public struct Item: Sendable, Equatable, Identifiable {
        public var id: UUID {
            commitment.id
        }

        public let commitment: Commitment
        /// How many due days in a row went by without it being done (0 = first ask).
        public let missedInARow: Int
        /// Whether it was already answered today.
        public let answeredToday: Outcome?
        /// Due before today and still not done (one-off commitments).
        public let isOverdue: Bool

        public init(commitment: Commitment, missedInARow: Int, answeredToday: Outcome?, isOverdue: Bool) {
            self.commitment = commitment
            self.missedInARow = missedInARow
            self.answeredToday = answeredToday
            self.isOverdue = isOverdue
        }
    }

    /// Everything to ask about on `day`: due or overdue (or pushed here with "Tomorrow"), active,
    /// sorted by check-in time.
    public static func items(for day: DayKey, in state: LifeState, calendar: Calendar = .current) -> [Item] {
        let yesterday = day.adding(days: -1, calendar: calendar)
        return state.active
            .filter { commitment in
                let created = DayKey(commitment.createdAt, calendar: calendar)
                guard created <= day else { return false }
                if created == day, !commitment.schedule.startsOnCreationDay(commitment, calendar: calendar) {
                    return false
                }
                // "Tomorrow" means tomorrow, even for a weekly or weekday commitment that isn't due then.
                return commitment.schedule.isDue(on: day, calendar: calendar)
                    || commitment.checkIn(on: yesterday)?.outcome == .notToday
            }
            .map { commitment in
                Item(
                    commitment: commitment,
                    missedInARow: missedInARow(commitment, before: day, calendar: calendar),
                    answeredToday: commitment.checkIn(on: day)?.outcome,
                    isOverdue: isOverdue(commitment, on: day)
                )
            }
            .sorted { lhs, rhs in
                if lhs.isOverdue != rhs.isOverdue {
                    return lhs.isOverdue
                }
                return lhs.commitment.checkInTime < rhs.commitment.checkInTime
            }
    }

    /// Items still waiting for an answer today.
    public static func open(for day: DayKey, in state: LifeState, calendar: Calendar = .current) -> [Item] {
        items(for: day, in: state, calendar: calendar).filter { $0.answeredToday == nil }
    }

    /// Items whose check-in time has passed today without an answer: the agent should follow up now.
    public static func followUps(at now: Date, in state: LifeState, calendar: Calendar = .current) -> [Item] {
        let day = DayKey(now, calendar: calendar)
        return open(for: day, in: state, calendar: calendar)
            .filter { $0.commitment.checkInTime.on(day, calendar: calendar) <= now }
    }

    static func isOverdue(_ commitment: Commitment, on day: DayKey) -> Bool {
        if case let .once(due?) = commitment.schedule {
            return due < day
        }
        return false
    }

    /// The first day the commitment can be asked about: its creation day, or the next one when it
    /// was made after that day's check-in time (see `Schedule.startsOnCreationDay`).
    static func firstAskDay(_ commitment: Commitment, calendar: Calendar) -> DayKey {
        let created = DayKey(commitment.createdAt, calendar: calendar)
        return commitment.schedule.startsOnCreationDay(commitment, calendar: calendar)
            ? created : created.adding(days: 1, calendar: calendar)
    }

    /// Consecutive previous due days answered "not today" or not answered at all.
    public static func missedInARow(_ commitment: Commitment, before day: DayKey, calendar: Calendar = .current) -> Int {
        let start = firstAskDay(commitment, calendar: calendar)
        var count = 0
        var cursor = day.adding(days: -1, calendar: calendar)
        var guardDays = 0
        while cursor >= start, guardDays < 365 {
            guardDays += 1
            defer { cursor = cursor.adding(days: -1, calendar: calendar) }
            guard commitment.schedule.isDue(on: cursor, calendar: calendar) else { continue }
            if commitment.checkIn(on: cursor)?.outcome == .done {
                break
            }
            count += 1
        }
        return count
    }

    /// Current run of consecutive due days marked done (for recurring commitments).
    public static func streak(_ commitment: Commitment, today: DayKey, calendar: Calendar = .current) -> Int {
        let start = firstAskDay(commitment, calendar: calendar)
        var day = commitment.checkIn(on: today)?.outcome == .done ? today : today.adding(days: -1, calendar: calendar)
        var count = 0
        var guardDays = 0
        while day >= start, guardDays < 3650 {
            guardDays += 1
            if commitment.schedule.isDue(on: day, calendar: calendar) {
                guard commitment.checkIn(on: day)?.outcome == .done else { break }
                count += 1
            }
            day = day.adding(days: -1, calendar: calendar)
        }
        return count
    }

    /// Records an answer. One-off commitments finish on done/dropped; recurring ones only stop on dropped.
    public static func record(
        _ outcome: Outcome, note: String = "", for id: UUID, on day: DayKey, at now: Date, in state: inout LifeState
    ) {
        state.update(id) { commitment in
            // Dropping a habit after doing it today retires it but keeps today's Done.
            if outcome == .dropped, commitment.checkIn(on: day)?.outcome == .done {
                commitment.status = .dropped
                commitment.endedAt = now
                return
            }
            commitment.history.removeAll { $0.day == day }
            commitment.history.append(CheckIn(day: day, outcome: outcome, note: note.trimmed, at: now))
            switch outcome {
            // `endedAt` keeps the real time it ended: answering an older card records the answer on
            // that card's day, but the commitment was still open on the days in between.
            case .dropped:
                commitment.status = .dropped
                commitment.endedAt = now
            case .done:
                if !commitment.schedule.isRecurring {
                    commitment.status = .done
                    commitment.endedAt = now
                }
            case .notToday:
                break
            }
        }
    }
}

/// How the agent words its check-ins. Plain, direct, never guilt-tripping.
public enum CheckInVoice {
    /// "Apply for the Stripe job" → "Did you apply for the Stripe job?"
    public static func question(for item: Agenda.Item) -> String {
        // "Spend one hour on my own thing" → "Did you spend one hour on your own thing today?"
        let action = lowerFirst(Voice.secondPerson(item.commitment.shortTitle.trimmed))
        let today = item.commitment.schedule.isRecurring ? " today" : ""
        switch item.missedInARow {
        case 0:
            return "Did you \(action)\(today)?"
        case 1, 2:
            return item.commitment.schedule.isRecurring
                ? "Did you \(action) today? It slipped yesterday."
                : "You were going to \(action). Done yet?"
        default:
            return "\(item.missedInARow) days without \"\(item.commitment.shortTitle.trimmed)\". What's really in the way?"
        }
    }

    /// One-line nudge used in the morning briefing.
    public static func briefing(open: [Agenda.Item]) -> String {
        switch open.count {
        case 0: return "Nothing waiting on you. Add what you said you'd do."
        case 1: return "One thing today: \(open[0].commitment.shortTitle.trimmed)."
        default:
            let first = open[0].commitment.shortTitle.trimmed
            return "\(open.count) things today. Start with: \(first)."
        }
    }

    static func lowerFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        // Keep acronyms and names like "I" or "AWS" as written.
        let second = text.dropFirst().first
        if first.isUppercase, let second, second.isUppercase {
            return text
        }
        if text.hasPrefix("I ") {
            return text
        }
        return first.lowercased() + text.dropFirst()
    }
}
