import Foundation

/// The Path: the ordered jumps from where you are today to where you want to be
/// ("I want to be an investor"). The current jump feeds the coach as a commitment.
public struct PathMap: Codable, Sendable, Equatable {
    public struct Jump: Codable, Sendable, Equatable, Identifiable {
        public var id: UUID
        public var title: String
        /// Why this jump matters, or how you'll know it's done.
        public var detail: String
        /// The first concrete action for this jump; becomes a commitment when the jump is current.
        public var firstStep: String
        public var doneAt: Date?
        /// The coach commitment created for this jump's first step, if any.
        public var commitmentID: UUID?
        /// True when making this jump is what finished its first step, so reopening the jump
        /// undoes only that. Optional so older saved paths decode unchanged.
        public var finishedStep: Bool?
        /// True when the first step is a commitment the user already had (linked, not created), so
        /// changing or deleting the jump lets go of it instead of withdrawing it.
        public var borrowedStep: Bool?
        /// The same-day answer (and reason) that making the jump replaced, restored on reopen.
        public var displacedCheckIn: CheckIn?
        /// Conversation cards making the jump changed, with the answer each showed before.
        public var cardsBefore: [CardAnswer]?
        /// Koe's "Jump done" message, taken back if the jump is reopened.
        public var doneMessageID: UUID?

        public init(
            id: UUID = UUID(),
            title: String,
            detail: String = "",
            firstStep: String = "",
            doneAt: Date? = nil,
            commitmentID: UUID? = nil
        ) {
            self.id = id
            self.title = title
            self.detail = detail
            self.firstStep = firstStep
            self.doneAt = doneAt
            self.commitmentID = commitmentID
        }

        public var isDone: Bool {
            doneAt != nil
        }

        /// What the coach follows up on: the first step, or the jump itself when there's none.
        public var action: String {
            firstStep.isBlank ? title : firstStep
        }
    }

    /// A check-in card's answer before making a jump changed it.
    public struct CardAnswer: Codable, Sendable, Equatable {
        public var messageID: UUID
        public var answer: Outcome?

        public init(messageID: UUID, answer: Outcome?) {
            self.messageID = messageID
            self.answer = answer
        }
    }

    /// Where you want to be, in your words. "An angel investor writing $25k checks."
    public var destination: String
    /// Where you are today. "Product manager, $40k saved, no deal flow."
    public var startingPoint: String
    public var jumps: [Jump]
    public var createdAt: Date

    public init(destination: String, startingPoint: String = "", jumps: [Jump] = [], createdAt: Date) {
        self.destination = destination
        self.startingPoint = startingPoint
        self.jumps = jumps
        self.createdAt = createdAt
    }

    public static let maxJumps = 8

    /// The first jump not done yet.
    public var current: Jump? {
        jumps.first { !$0.isDone }
    }

    public var doneCount: Int {
        jumps.filter(\.isDone).count
    }

    /// 0…1 progress along the path.
    public var progress: Double {
        jumps.isEmpty ? 0 : Double(doneCount) / Double(jumps.count)
    }

    public var isComplete: Bool {
        !jumps.isEmpty && jumps.allSatisfy(\.isDone)
    }
}

/// Pure operations on the path. Keeps the coach in sync: the current jump's first step
/// is an active commitment until it is done, so the coach checks in on it.
public enum PathPlanner {
    /// Saves a (new or edited) path and makes sure the current jump is being followed up.
    public static func set(_ path: PathMap, in state: inout LifeState, at now: Date, calendar: Calendar = .current) {
        var path = path
        path.jumps = Array(path.jumps.filter { !$0.title.isBlank }.prefix(PathMap.maxJumps))
        // Any change to the current jump's wording, even just its date or time, re-reads the step.
        let previous = path.current.flatMap { current in state.path?.jumps.first { $0.id == current.id } }
        // Compare the action itself (the first step, or the title when there's none), so renaming
        // the milestone alone doesn't restart a step.
        let stepChanged = previous.map { $0.action != path.current?.action } ?? false
        withdrawObsoleteSteps(keeping: path.current?.commitmentID, from: state.path, in: &state, at: now, calendar: calendar)
        // Unlink steps that were dropped or deleted. A first step already done stays done (it can
        // finish before its jump does), unless its wording changed and it is a new action.
        for index in path.jumps.indices where !path.jumps[index].isDone {
            guard let id = path.jumps[index].commitmentID else { continue }
            let status = state.commitment(id)?.status
            let reworded = path.jumps[index].id == path.current?.id && stepChanged
            let borrowed = path.jumps[index].borrowedStep == true
            if status == nil || status == .dropped || (status == .done && reworded) || (borrowed && reworded) {
                path.jumps[index].commitmentID = nil
                path.jumps[index].borrowedStep = nil
            }
        }
        state.path = path
        followCurrent(in: &state, at: now, calendar: calendar, stepChanged: stepChanged)
    }

    /// Marks a jump done, finishes its commitment, and starts following the next one.
    public static func complete(_ jumpID: UUID, in state: inout LifeState, at now: Date, calendar: Calendar = .current) {
        guard var path = state.path, let index = path.jumps.firstIndex(where: { $0.id == jumpID }) else { return }
        path.jumps[index].doneAt = now
        if let commitmentID = path.jumps[index].commitmentID, state.commitment(commitmentID)?.status == .active {
            let day = DayKey(now, calendar: calendar)
            path.jumps[index].finishedStep = true
            path.jumps[index].displacedCheckIn = state.commitment(commitmentID)?.history.last { $0.day == day }
            Agenda.record(.done, for: commitmentID, on: day, at: now, in: &state)
            // A habit the jump borrowed (linked from the plan) keeps going; a one-off step is finished.
            state.update(commitmentID) { commitment in
                if !commitment.schedule.isRecurring {
                    commitment.status = .done
                    commitment.endedAt = now
                }
            }
            // A borrowed habit keeps going: only today's card is answered; older days stay open to answer.
            let onlyDay = state.commitment(commitmentID)?.schedule.isRecurring == true ? day : nil
            path.jumps[index].cardsBefore = markCardsDone(
                for: commitmentID, onlyDay: onlyDay, replacing: path.jumps[index].displacedCheckIn, in: &state
            )
            if state.coach.awaitingReasonFor == commitmentID {
                state.coach.awaitingReasonFor = nil
            }
        }
        let next = path.current
        let text = next.map { "Jump done: \(path.jumps[index].title). Next up: \($0.title)." }
            ?? "That was the last jump. You're there: \(path.destination). Time to map the next one?"
        let message = ThreadMessage(at: now, author: .coach, text: text)
        state.thread.append(message)
        path.jumps[index].doneMessageID = message.id
        state.path = path
        followCurrent(in: &state, at: now, calendar: calendar)
    }

    /// Undoes "done" on a jump (a mis-tap). Later jumps keep their state. The jump's first step
    /// becomes an active commitment again (minus the "done" that `complete` recorded), and a
    /// step that `complete` started for the next jump is withdrawn if it hasn't been answered yet.
    public static func reopen(_ jumpID: UUID, in state: inout LifeState, at now: Date, calendar: Calendar = .current) {
        guard var path = state.path, let index = path.jumps.firstIndex(where: { $0.id == jumpID }),
              let doneAt = path.jumps[index].doneAt else { return }
        let previous = path.current
        path.jumps[index].doneAt = nil
        let finishedStep = path.jumps[index].finishedStep == true
        let displaced = path.jumps[index].displacedCheckIn
        let cardsBefore = path.jumps[index].cardsBefore
        path.jumps[index].finishedStep = nil
        path.jumps[index].displacedCheckIn = nil
        path.jumps[index].cardsBefore = nil
        // Take back Koe's "Jump done" message, so doing it again doesn't say it twice.
        if let doneMessage = path.jumps[index].doneMessageID {
            state.thread.removeAll { $0.id == doneMessage }
            path.jumps[index].doneMessageID = nil
        }
        // A step the user finished on their own stays done; only undo what `complete` did.
        if finishedStep, let id = path.jumps[index].commitmentID, state.commitment(id)?.status != .dropped {
            let day = DayKey(doneAt, calendar: calendar)
            state.update(id) { commitment in
                commitment.history.removeAll { $0.day == day && $0.outcome == .done }
                // Bring back the answer the jump replaced, with its reason.
                if let displaced, !commitment.history.contains(where: { $0.day == displaced.day }) {
                    commitment.history.append(displaced)
                    commitment.history.sort { $0.at < $1.at }
                }
                commitment.status = .active
                commitment.endedAt = nil
            }
            // Cards show what they showed before the jump.
            for card in cardsBefore ?? [] {
                guard let message = state.thread.firstIndex(where: { $0.id == card.messageID }),
                      case let .checkIn(cardID, askedDay, _) = state.thread[message].kind else { continue }
                state.thread[message].kind = .checkIn(commitmentID: cardID, day: askedDay, answer: card.answer)
            }
        }
        if let previous, previous.id != path.current?.id,
           let nextIndex = path.jumps.firstIndex(where: { $0.id == previous.id }),
           previous.borrowedStep != true, let id = previous.commitmentID, let next = state.commitment(id),
           next.status == .active, next.history.isEmpty
        {
            // Like withdrawing a step: one that was asked about on past days is dropped with its
            // end date so those days' pies stay put; one never asked about leaves no trace.
            if wasAskedBefore(next, today: DayKey(now, calendar: calendar), calendar: calendar) {
                state.update(id) {
                    $0.status = .dropped
                    $0.endedAt = now
                }
                state.retireOpenCards(for: id, as: .dropped)
            } else {
                state.commitments.removeAll { $0.id == id }
            }
            path.jumps[nextIndex].commitmentID = nil
        }
        state.path = path
        followCurrent(in: &state, at: now, calendar: calendar)
    }

    /// After making a jump, the step's cards show Done: open ones, and the card whose "Tomorrow"
    /// today's Done replaced (the latest one answered Tomorrow). Returns what they showed.
    private static func markCardsDone(
        for id: UUID, onlyDay: DayKey?, replacing displaced: CheckIn?, in state: inout LifeState
    ) -> [PathMap.CardAnswer] {
        var replacedCard: Int?
        if displaced?.outcome == .notToday {
            replacedCard = state.thread.lastIndex { message in
                guard case let .checkIn(cardID, _, answer) = message.kind else { return false }
                return cardID == id && answer == .notToday
            }
        }
        var before: [PathMap.CardAnswer] = []
        for message in state.thread.indices {
            guard case let .checkIn(cardID, askedDay, answer) = state.thread[message].kind, cardID == id,
                  answer == nil || message == replacedCard, onlyDay == nil || askedDay == onlyDay else { continue }
            before.append(PathMap.CardAnswer(messageID: state.thread[message].id, answer: answer))
            state.thread[message].kind = .checkIn(commitmentID: id, day: askedDay, answer: .done)
        }
        return before
    }

    /// Steps the old path was following that the new one no longer asks about (the jump was
    /// deleted, or the path was mapped again) stop being followed up. A step with answers is
    /// dropped so its history stays; an unanswered one is removed. A commitment the path only
    /// borrowed is the user's own and keeps going.
    static func withdrawObsoleteSteps(
        keeping kept: UUID?, from old: PathMap?, in state: inout LifeState, at now: Date, calendar: Calendar
    ) {
        guard let old else { return }
        for jump in old.jumps where !jump.isDone && jump.borrowedStep != true {
            guard let id = jump.commitmentID, id != kept, let commitment = state.commitment(id),
                  commitment.status == .active else { continue }
            // A step that was never asked about leaves no trace; one that was open on past days is
            // dropped with its end date, so those days' pies stay as they were.
            if commitment.history.isEmpty, !wasAskedBefore(commitment, today: DayKey(now, calendar: calendar), calendar: calendar) {
                state.commitments.removeAll { $0.id == id }
            } else {
                state.update(id) {
                    $0.status = .dropped
                    $0.endedAt = now
                }
                state.retireOpenCards(for: id, as: .dropped)
            }
        }
    }

    /// Applies an edited first step. A step that already came due on earlier days and now gets a new
    /// schedule is retired as of now instead (rewriting its schedule would rewrite those days' pies);
    /// returns true then, so the caller follows the new step as a fresh commitment.
    private static func retireIfRescheduled(
        _ existing: Commitment, as draft: CommitmentParser.Draft, in state: inout LifeState, at now: Date, calendar: Calendar
    ) -> Bool {
        let today = DayKey(now, calendar: calendar)
        var updated = existing
        updated.schedule = draft.schedule
        updated.checkInTime = draft.checkInTime
        // The check-in time decides whether the creation day counted, so a time-only edit can change
        // the past too: retire when either version would have come due before today.
        let changesTiming = existing.schedule != draft.schedule || existing.checkInTime != draft.checkInTime
        let touchesPast = wasAskedBefore(existing, today: today, calendar: calendar)
            || wasAskedBefore(updated, today: today, calendar: calendar)
        guard changesTiming, touchesPast else {
            state.update(existing.id) {
                $0.title = draft.title
                $0.schedule = draft.schedule
                $0.checkInTime = draft.checkInTime
            }
            return false
        }
        state.update(existing.id) {
            $0.status = .dropped
            $0.endedAt = now
        }
        state.retireOpenCards(for: existing.id, as: .dropped)
        return true
    }

    /// Whether the commitment came due on some day before `today` (so it showed as open then).
    private static func wasAskedBefore(_ commitment: Commitment, today: DayKey, calendar: Calendar) -> Bool {
        var day = DayKey(commitment.createdAt, calendar: calendar)
        if !commitment.schedule.startsOnCreationDay(commitment, calendar: calendar) {
            day = day.adding(days: 1, calendar: calendar)
        }
        var checked = 0
        while day < today, checked < 366 {
            if commitment.schedule.isDue(on: day, calendar: calendar) {
                return true
            }
            day = day.adding(days: 1, calendar: calendar)
            checked += 1
        }
        return false
    }

    /// Ensures the current jump's first step exists as an active commitment.
    static func followCurrent(in state: inout LifeState, at now: Date, calendar: Calendar, stepChanged: Bool = false) {
        guard var path = state.path, let jump = path.current,
              let index = path.jumps.firstIndex(where: { $0.id == jump.id }) else { return }
        let action = jump.action
        let today = DayKey(now, calendar: calendar)
        var draft = CommitmentParser(calendar: calendar).parse(action, today: today).first
            ?? CommitmentParser.Draft(title: action.trimmed, schedule: .once(due: nil), checkInTime: .evening)
        if case .once(nil) = draft.schedule {
            draft.schedule = .once(due: today.adding(days: 7, calendar: calendar))
        }
        if let id = jump.commitmentID, let existing = state.commitment(id), existing.status == .done {
            return // The first step is finished; the jump itself is still ahead.
        }
        if jump.borrowedStep == true {
            return // The user's own commitment: the path follows it, never rewrites it.
        }
        if let id = jump.commitmentID, let existing = state.commitment(id), existing.status == .active {
            // The first step was edited: follow the new wording and date, keeping the history.
            // An unchanged step keeps its schedule, so re-saving doesn't push the default due date out.
            guard existing.title != draft.title || stepChanged else { return }
            if !retireIfRescheduled(existing, as: draft, in: &state, at: now, calendar: calendar) {
                return
            }
            path.jumps[index].commitmentID = nil
            state.path = path
        }
        // Already following the same action (from the plan, or a jump made before): link it, don't duplicate it.
        let linked = Set(path.jumps.compactMap(\.commitmentID))
        if let same = state.commitments.first(where: {
            $0.status == .active && !linked.contains($0.id) && $0.title.lowercased() == draft.title.lowercased()
        }) {
            path.jumps[index].commitmentID = same.id
            path.jumps[index].borrowedStep = true
            state.path = path
            return
        }
        let commitment = Commitment(
            title: draft.title,
            notes: "Path: \(jump.title)",
            schedule: draft.schedule,
            checkInTime: draft.checkInTime,
            createdAt: now
        )
        state.commitments.append(commitment)
        path.jumps[index].commitmentID = commitment.id
        state.path = path
    }

    /// A blank path to fill by hand when on-device AI isn't available.
    public static func template(destination: String, startingPoint: String, at now: Date) -> PathMap {
        PathMap(
            destination: destination,
            startingPoint: startingPoint,
            jumps: [
                .init(title: "Learn the game", detail: "What do people who are already there know that you don't?"),
                .init(title: "Get the first proof", detail: "The smallest real version of the thing, done once."),
                .init(title: "Build the base", detail: "Money, skills or network you need before the big move."),
                .init(title: "Make the leap", detail: "The move that makes it your life, not your plan."),
            ],
            createdAt: now
        )
    }

    /// Context for the path agent from what the user already wrote in the reset.
    public static func context(from state: LifeState) -> String {
        var lines: [String] = []
        if !state.direction.vision.isBlank {
            lines.append("VISION: " + state.direction.vision)
        }
        if !state.direction.identity.isBlank {
            lines.append("IDENTITY: " + state.direction.identity)
        }
        if !state.direction.yearGoal.isBlank {
            lines.append("YEAR GOAL: " + state.direction.yearGoal)
        }
        return lines.joined(separator: "\n")
    }
}
