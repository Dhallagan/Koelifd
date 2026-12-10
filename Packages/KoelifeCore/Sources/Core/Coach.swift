import Foundation

/// One message in the coach conversation.
public struct ThreadMessage: Codable, Sendable, Equatable, Identifiable {
    public enum Author: String, Codable, Sendable { case coach, user }

    public enum Kind: Codable, Sendable, Equatable {
        case text
        /// "Did you …?" with Done / Tomorrow / Drop. `answer` is filled once tapped.
        case checkIn(commitmentID: UUID, day: DayKey, answer: Outcome?)
        /// Commitments the coach just added from what the user said (with Undo).
        case added(commitmentIDs: [UUID], undone: Bool)
        /// A pattern nudge about a commitment that keeps slipping.
        case nudge(commitmentID: UUID)
        /// Evening Two Futures summary card.
        case futures(day: DayKey)
        /// A spoken brain dump from the user; `text` holds the transcript.
        case voiceNote(seconds: Int)
        /// A daily autopilot interrupt Koe sent on its own (the article's questions).
        case interrupt(promptID: String)
        /// A change Koe proposes and waits on (shrink, close the boss fight, redo the reset).
        case proposal(approvalID: UUID)
    }

    public var id: UUID
    public var at: Date
    public var author: Author
    public var text: String
    public var kind: Kind

    public init(id: UUID = UUID(), at: Date, author: Author, text: String, kind: Kind = .text) {
        self.id = id
        self.at = at
        self.author = author
        self.text = text
        self.kind = kind
    }
}

/// What the coach has already said, so it never repeats itself.
public struct CoachMemory: Codable, Sendable, Equatable {
    public var lastBriefing: DayKey?
    public var lastFutures: DayKey?
    /// "commitmentID|yyyy-MM-dd" for check-ins already asked.
    public var askedCheckIns: Set<String>
    /// "commitmentID|yyyy-MM-dd" for nudges already sent.
    public var nudges: Set<String>
    /// Set after "Tomorrow": the next thing the user types is saved as the reason.
    public var awaitingReasonFor: UUID?

    public init(
        lastBriefing: DayKey? = nil,
        lastFutures: DayKey? = nil,
        askedCheckIns: Set<String> = [],
        nudges: Set<String> = [],
        awaitingReasonFor: UUID? = nil
    ) {
        self.lastBriefing = lastBriefing
        self.lastFutures = lastFutures
        self.askedCheckIns = askedCheckIns
        self.nudges = nudges
        self.awaitingReasonFor = awaitingReasonFor
    }
}

/// The coach's behaviour. Deterministic and pure so every message can be tested.
/// A language model can improve wording and extraction, but nothing depends on it.
public enum CoachEngine {
    /// Days in a row a commitment can slip before the coach asks what's really in the way.
    public static let nudgeAfterMisses = 3

    /// First message after the reset.
    public static func welcome(_ state: inout LifeState, created: [Commitment], at now: Date, calendar: Calendar = .current) {
        var lines = ["That was the hard part. From now on I'll check in on what you said you'd do:"]
        for commitment in created {
            lines.append("• \(commitment.shortTitle) · \(commitment.schedule.label.lowercasedFirst) at \(commitment.checkInTime)")
        }
        lines.append("Answer with Done, Tomorrow or Drop. You can also just tell me new things you'll do.")
        if state.path == nil {
            lines
                .append(
                    "When you're ready, open Two Futures and map your path: the jumps from where you are today to where you want to be."
                )
        }
        state.thread.append(ThreadMessage(at: now, author: .coach, text: lines.joined(separator: "\n")))
        if !created.isEmpty {
            state.thread.append(ThreadMessage(
                at: now, author: .coach, text: "", kind: .added(commitmentIDs: created.map(\.id), undone: false)
            ))
        }
        state.coach.lastBriefing = DayKey(now, calendar: calendar)
    }

    /// Brings the conversation up to date: morning briefing, due check-ins, nudges and the evening card.
    /// Call on launch, on foreground and after notifications. Idempotent.
    public static func refresh(_ state: inout LifeState, at now: Date, calendar: Calendar = .current) {
        guard state.hasStarted else { return }
        let today = DayKey(now, calendar: calendar)

        if state.coach.lastBriefing != today, calendar.component(.hour, from: now) >= 5 {
            state.coach.lastBriefing = today
            let open = Agenda.open(for: today, in: state, calendar: calendar)
            var text = greeting(at: now, calendar: calendar) + " " + CheckInVoice.briefing(open: open)
            if !state.direction.identity.isBlank {
                text += "\nRemember: \(ResetSession.headline(state.direction.identity.trimmed, maxLength: 60))"
            }
            state.thread.append(ThreadMessage(at: now, author: .coach, text: text))
        }

        for item in Agenda.followUps(at: now, in: state, calendar: calendar) {
            let id = item.commitment.id
            if item.missedInARow >= nudgeAfterMisses {
                let key = "\(id)|\(today.id)"
                if !state.coach.nudges.contains(key) {
                    state.coach.nudges.insert(key)
                    state.thread.append(ThreadMessage(
                        at: now, author: .coach, text: nudgeText(for: item, direction: state.direction),
                        kind: .nudge(commitmentID: id)
                    ))
                }
            }
            let key = "\(id)|\(today.id)"
            guard !state.coach.askedCheckIns.contains(key) else { continue }
            state.coach.askedCheckIns.insert(key)
            state.thread.append(ThreadMessage(
                at: now, author: .coach, text: CheckInVoice.question(for: item),
                kind: .checkIn(commitmentID: id, day: today, answer: nil)
            ))
        }

        let reviewTime = state.settings.eveningReview.on(today, calendar: calendar)
        // Review any day with something on it, including one-offs already finished today.
        let futures = TwoFutures.on(today, in: state, calendar: calendar)
        if now >= reviewTime, state.coach.lastFutures != today, futures.forVision + futures.forAntiVision + futures.open > 0 {
            state.coach.lastFutures = today
            state.thread.append(ThreadMessage(at: now, author: .coach, text: futures.headline, kind: .futures(day: today)))
        }
    }

    /// The user tapped Done / Tomorrow / Drop (in the thread or on a notification).
    public static func answer(
        _ outcome: Outcome, commitmentID: UUID, day: DayKey, in state: inout LifeState, at now: Date, calendar: Calendar = .current
    ) {
        // A finished or dropped commitment can't be answered again (an old card, a stale notification).
        guard let commitment = state.commitment(commitmentID), commitment.status == .active else { return }
        // "Tomorrow" on an older card means the day after the tap, so it's recorded today;
        // Done and Drop keep the day they were asked about.
        let recordDay = outcome == .notToday ? max(day, DayKey(now, calendar: calendar)) : day
        Agenda.record(outcome, for: commitmentID, on: recordDay, at: now, in: &state)
        // Mark the open check-in bubbles for this day as answered; once the commitment is
        // finished, retire its cards from earlier days too.
        let finished = state.commitment(commitmentID)?.status != .active
        for index in state.thread.indices {
            guard case let .checkIn(id, askedDay, previous) = state.thread[index].kind, id == commitmentID else { continue }
            // Same day: show the latest answer, even if it revises an earlier one (Tomorrow, then Done).
            // Other days: only retire cards still waiting, once the commitment is finished.
            if askedDay == day || askedDay == recordDay || (finished && previous == nil) {
                state.thread[index].kind = .checkIn(commitmentID: id, day: askedDay, answer: outcome)
            }
        }
        state.coach.askedCheckIns.insert("\(commitmentID)|\(day.id)")
        let label = switch outcome {
        case .done: "Done"
        case .notToday: "Tomorrow"
        case .dropped: "Drop"
        }
        state.thread.append(ThreadMessage(at: now, author: .user, text: label))
        state.thread.append(ThreadMessage(
            at: now,
            author: .coach,
            text: reply(to: outcome, for: commitment, in: state, day: recordDay, calendar: calendar)
        ))
        state.coach.awaitingReasonFor = outcome == .notToday ? commitmentID : nil
    }

    /// The user typed something into the thread.
    /// Returns drafts the caller may refine with a language model before calling `add`.
    public static func userSaid(
        _ text: String,
        in state: inout LifeState,
        at now: Date,
        calendar: Calendar = .current
    ) -> [CommitmentParser.Draft] {
        let text = text.trimmed
        guard !text.isEmpty else { return [] }
        state.thread.append(ThreadMessage(at: now, author: .user, text: text))
        let pending = state.pendingReasonFor
        state.coach.awaitingReasonFor = nil
        if let id = pending, let commitment = state.commitment(id) {
            let today = DayKey(now, calendar: calendar)
            state.update(id) { entry in
                if let index = entry.history.lastIndex(where: { $0.day <= today && $0.outcome == .notToday }) {
                    entry.history[index].note = text
                }
            }
            state.thread.append(ThreadMessage(at: now, author: .coach, text: reasonReply(text, commitment: commitment)))
            return []
        }
        return CommitmentParser(calendar: calendar).parse(text, today: DayKey(now, calendar: calendar))
    }

    /// Adds commitments the user described and confirms them in the thread.
    public static func add(_ drafts: [CommitmentParser.Draft], in state: inout LifeState, at now: Date) {
        guard !drafts.isEmpty else {
            state.thread.append(ThreadMessage(
                at: now, author: .coach,
                text: "Noted. If that's something you'll do, tell me when, like \"by Friday\" or \"every morning at 7\", and I'll check in."
            ))
            return
        }
        // Saying something again (a brain dump that repeats a to-do) doesn't make a second copy.
        var seen = Set(state.active.map { $0.title.lowercased() })
        var repeated: [String] = []
        var created: [Commitment] = []
        for draft in drafts {
            guard seen.insert(draft.title.lowercased()).inserted else {
                repeated.append(draft.title)
                continue
            }
            created.append(Commitment(title: draft.title, schedule: draft.schedule, checkInTime: draft.checkInTime, createdAt: now))
        }
        guard !created.isEmpty else {
            let list = repeated.map { "• \($0)" }
            state.thread.append(ThreadMessage(
                at: now, author: .coach, text: (["I'm already holding you to that:"] + list).joined(separator: "\n")
            ))
            return
        }
        state.commitments += created
        let summary = created.map { "• \($0.shortTitle) · \($0.schedule.label.lowercasedFirst), I'll ask at \($0.checkInTime)" }
        let intro = created.count == 1 ? "Got it. I'll hold you to this:" : "Got it. I'll hold you to these:"
        state.thread.append(ThreadMessage(at: now, author: .coach, text: ([intro] + summary).joined(separator: "\n")))
        state.thread.append(ThreadMessage(at: now, author: .coach, text: "", kind: .added(commitmentIDs: created.map(\.id), undone: false)))
    }

    /// After a brain dump: what you said that isn't a to-do, echoed back so nothing feels lost.
    public static func keepThoughts(_ thoughts: [String], in state: inout LifeState, at now: Date) {
        guard !thoughts.isEmpty else { return }
        let lines = thoughts.prefix(6).map { "• \($0)" }
        state.thread.append(ThreadMessage(
            at: now, author: .coach,
            text: (["Also on your mind, not to-dos:"] + lines).joined(separator: "\n")
        ))
    }

    /// Undo for an `.added` message: removes those commitments if they have no history yet.
    public static func undoAdded(messageID: UUID, in state: inout LifeState) {
        guard let index = state.thread.firstIndex(where: { $0.id == messageID }),
              case .added(let ids, false) = state.thread[index].kind else { return }
        let removed = Set(state.commitments.filter { ids.contains($0.id) && $0.history.isEmpty }.map(\.id))
        state.commitments.removeAll { removed.contains($0.id) }
        state.thread[index].kind = .added(commitmentIDs: ids, undone: true)
        // Questions already asked about them go too, or they'd linger as plain messages.
        state.thread.removeAll { message in
            if case let .checkIn(id, _, _) = message.kind {
                return removed.contains(id)
            }
            return false
        }
    }

    // MARK: Wording

    static func greeting(at now: Date, calendar: Calendar) -> String {
        let hour = calendar.component(.hour, from: now)
        switch hour {
        case 5 ..< 12: return "Morning."
        case 12 ..< 17: return "Afternoon."
        default: return "Evening."
        }
    }

    static func reply(to outcome: Outcome, for commitment: Commitment, in state: LifeState, day: DayKey, calendar: Calendar) -> String {
        switch outcome {
        case .done:
            if commitment.schedule.isRecurring, let updated = state.commitment(commitment.id) {
                let streak = Agenda.streak(updated, today: day, calendar: calendar)
                return streak > 1 ? "Logged. \(streak) days in a row." : "Logged. That's a vote for who you said you're becoming."
            }
            return "Done and crossed off. One less thing living in your head."
        case .notToday:
            return "Okay, I'll ask again tomorrow. What got in the way? (One line is enough.)"
        case .dropped:
            return "Dropped. Better a clear no than a quiet maybe."
        }
    }

    static func reasonReply(_ reason: String, commitment: Commitment) -> String {
        let obstacle = reason.count < 40 ? "\"\(reason.lowercasedFirst)\"" : "that"
        return "Noted. Tomorrow, make \"\(commitment.shortTitle)\" the first thing, before \(obstacle) gets a chance."
    }

    static func nudgeText(for item: Agenda.Item, direction: Direction) -> String {
        var text = "\"\(item.commitment.shortTitle)\" has slipped \(item.missedInARow) days running."
        let antiVision = ResetSession.headline(direction.antiVision, maxLength: 60)
        if !antiVision.isEmpty {
            // A quote that already ends a sentence ends ours too (no `."."`).
            let end = antiVision.last.map { ".!?…".contains($0) } == true ? "" : "."
            text += " You wrote that you refuse this future: \"\(antiVision)\"\(end)"
        }
        text += " Make it smaller, move it, or drop it. Which one?"
        return text
    }
}

/// The Two Futures summary: every answer is a vote for the life you want or the one you refuse.
public struct TwoFutures: Sendable, Equatable {
    public let day: DayKey
    public let forVision: Int
    public let forAntiVision: Int
    public let open: Int

    public init(day: DayKey, forVision: Int, forAntiVision: Int, open: Int) {
        self.day = day
        self.forVision = forVision
        self.forAntiVision = forAntiVision
        self.open = open
    }

    public static func on(_ day: DayKey, in state: LifeState, calendar: Calendar = .current) -> Self {
        // Every answer recorded that day counts, whatever the commitment's status or schedule
        // (a late Tomorrow, a finished one-off); the agenda only decides what is still open.
        let answers = state.commitments.compactMap { $0.checkIn(on: day)?.outcome }
        let yes = answers.filter { $0 == .done }.count
        let against = answers.filter { $0 == .notToday }.count
        // What was still open that day: a commitment finished or dropped later was active then,
        // so finishing it today doesn't rewrite an earlier day's pie.
        var asOfDay = state
        for index in asOfDay.commitments.indices where asOfDay.commitments[index].status != .active {
            let commitment = asOfDay.commitments[index]
            let lastAnswer = commitment.history.map(\.day).max()
            let ended = [lastAnswer, commitment.endedAt.map { DayKey($0, calendar: calendar) }].compactMap(\.self).max()
            if let ended, ended > day {
                asOfDay.commitments[index].status = .active
            }
        }
        let open = Agenda.items(for: day, in: asOfDay, calendar: calendar).filter { $0.answeredToday == nil }.count
        return Self(day: day, forVision: yes, forAntiVision: against, open: open)
    }

    /// Votes over the last `days` days, for the needle.
    public static func week(
        ending today: DayKey,
        in state: LifeState,
        days: Int = 7,
        calendar: Calendar = .current
    ) -> (forVision: Int, forAntiVision: Int) {
        var yes = 0
        var against = 0
        for commitment in state.commitments {
            for checkIn in commitment.history where checkIn.day <= today && checkIn.day > today.adding(days: -days, calendar: calendar) {
                if checkIn.outcome == .done {
                    yes += 1
                }
                if checkIn.outcome == .notToday {
                    against += 1
                }
            }
        }
        return (yes, against)
    }

    /// 0…1: kept out of everything on the day, still-open items included, so "1 of 3 kept"
    /// draws a third of a pie. Nil when there was nothing on the day.
    public var kept: Double? {
        let total = forVision + forAntiVision + open
        return total == 0 ? nil : Double(forVision) / Double(total)
    }

    /// 0…1: share of votes for the life you want. 0.5 when there's nothing yet.
    public var needle: Double {
        let total = forVision + forAntiVision
        return total == 0 ? 0.5 : Double(forVision) / Double(total)
    }

    public var headline: String {
        if forVision == 0, forAntiVision == 0 {
            return "No votes yet today. There's still time."
        }
        if forVision >= forAntiVision {
            return "Today you voted for the life you want: \(forVision) to \(forAntiVision)."
        }
        return "Today leaned toward the life you refuse: \(forAntiVision) to \(forVision). Tomorrow's a new vote."
    }
}

extension String {
    var lowercasedFirst: String {
        guard let first else { return self }
        return first.lowercased() + dropFirst()
    }
}

public extension LifeState {
    /// The commitment Koe is waiting on a reason for, only while that question still applies:
    /// it's still active and its latest answer is still "Tomorrow".
    var pendingReasonFor: UUID? {
        guard let id = coach.awaitingReasonFor, let commitment = commitment(id),
              commitment.status == .active, commitment.history.last?.outcome == .notToday else { return nil }
        return id
    }

    /// Marks a commitment's unanswered check-in cards with `outcome`, so a finished or withdrawn
    /// commitment never leaves Done / Tomorrow / Drop on screen that can't be answered.
    mutating func retireOpenCards(for commitmentID: UUID, as outcome: Outcome) {
        for index in thread.indices {
            if case let .checkIn(id, day, nil) = thread[index].kind, id == commitmentID {
                thread[index].kind = .checkIn(commitmentID: id, day: day, answer: outcome)
            }
        }
    }
}
