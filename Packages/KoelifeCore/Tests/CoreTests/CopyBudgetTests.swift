import Core
import Foundation
import Testing

/// Koe's wordiness budget (docs/design/screenshot-evals.md): every message is one short line,
/// at most 16 words, however long the person's own titles, goals and identity are.
/// A bulleted list may add one line per to-do; those lines don't count.
@Suite("Copy budget")
struct CopyBudgetTests {
    static let maxWords = 16

    /// Made-up, paragraph-long inputs: the kind an AI import or a chatty reset produces.
    static let longTitles = [
        "Send five personalised outreach emails to founders, each with a concrete example of a problem I solved last year",
        "Write a one-page memo on why my operations background and product sense fit a senior role at a fast-growing startup",
        "Draft the first chapter of the field guide and share it with three readers who will tell me the truth",
    ]
    static let direction = Direction(
        identity: "You are a patient, curious builder who finishes what you start, ships every week and keeps your evenings free",
        vision: "You want to run a small studio with two friends, building tools people pay for, from a house near the coast",
        antiVision: "In ten years, you could still be sitting in the same meetings, waiting for permission that never comes",
        yearGoal: "Launch a paid product with at least one hundred customers who renew without being chased",
        currentFocus: "Ship the beta of the field guide app to twenty testers and collect feedback every Friday"
    )
    static let boss = BossFight(
        title: "Ship the beta of the field guide app to twenty testers before the end of the month",
        startsOn: day(2026, 11, 20), endsOn: day(2026, 12, 20)
    )
    static let game = Game(
        stakes: "Ten more years of the same commute and the same quiet resentment about the work I never tried",
        win: "A studio of my own where the work I make pays the rent and I choose every project",
        mission: "Prove that a small, calm team can build something people love without burning out along the way",
        boss: boss
    )

    static func words(_ text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count { $0.contains { $0.isLetter || $0.isNumber } }
    }

    /// The words in a message, leaving out bulleted list lines ("• Title · 9:00 AM").
    static func budgetWords(_ text: String) -> Int {
        text.split(whereSeparator: \.isNewline)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("•") }
            .map { words(String($0)) }
            .reduce(0, +)
    }

    static func expectWithinBudget(_ text: String, _ label: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let count = budgetWords(text)
        #expect(count <= maxWords, "\(label) has \(count) words: \(text)", sourceLocation: sourceLocation)
        #expect(!text.isEmpty, "\(label) is empty", sourceLocation: sourceLocation)
    }

    /// A started state with three long daily commitments that have slipped for a while.
    static func longState() -> LifeState {
        let commitments = longTitles.enumerated().map { index, title in
            Commitment(
                title: title, schedule: .daily, checkInTime: TimeOfDay(hour: 9 + index),
                createdAt: at(2026, 11, 20)
            )
        }
        var state = started(commitments)
        state.direction = direction
        state.koe.game = game
        return state
    }

    @Test("Every message Koe writes stays within 16 words with long inputs")
    func coachThread() {
        var state = Self.longState()
        let created = state.commitments

        CoachEngine.welcome(&state, created: created, at: at(2026, 12, 2, 8), calendar: utc)
        // Morning briefing, then check-ins (3+ misses, so nudges too) after every check-in time.
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 8, 30), calendar: utc)
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 12), calendar: utc)
        // Every answer, a reason for "Tomorrow", the next move and the evening card.
        CoachEngine.answer(.done, commitmentID: created[0].id, day: day(2026, 12, 2), in: &state, at: at(2026, 12, 2, 13), calendar: utc)
        CoachEngine.answer(
            .notToday,
            commitmentID: created[1].id,
            day: day(2026, 12, 2),
            in: &state,
            at: at(2026, 12, 2, 13),
            calendar: utc
        )
        _ = CoachEngine.userSaid(
            "Honestly I kept rewriting the first paragraph and then the afternoon disappeared into meetings again",
            in: &state, at: at(2026, 12, 2, 13, 5), calendar: utc
        )
        CoachEngine.askNextMove(in: &state, at: at(2026, 12, 2, 14), calendar: utc)
        CoachEngine.answer(.dropped, commitmentID: created[2].id, day: day(2026, 12, 2), in: &state, at: at(2026, 12, 2, 15), calendar: utc)
        CoachEngine.askNextMove(in: &state, at: at(2026, 12, 2, 16), calendar: utc)
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 22), calendar: utc)

        let koe = state.thread.filter { $0.author == .coach && !$0.text.isEmpty }
        #expect(koe.count >= 8, "expected a full day of messages, got \(koe.count)")
        for message in koe {
            Self.expectWithinBudget(message.text, "\(message.kind)")
        }
    }

    @Test("Check-in questions stay short at 0, 1-2 and 3+ misses, recurring or one-off")
    func checkInQuestions() {
        for title in Self.longTitles {
            for schedule in [Schedule.daily, .once(due: day(2026, 12, 1))] {
                let commitment = Commitment(title: title, schedule: schedule, checkInTime: TimeOfDay(hour: 9), createdAt: at(2026, 11, 20))
                for misses in [0, 1, 2, 3, 7] {
                    let item = Agenda.Item(commitment: commitment, missedInARow: misses, answeredToday: nil, isOverdue: misses > 0)
                    Self.expectWithinBudget(CheckInVoice.question(for: item), "question, \(misses) misses")
                    Self.expectWithinBudget(KoeVoice.checkInBody(item, game: Self.game), "check-in notification, \(misses) misses")
                }
            }
        }
    }

    @Test("Koe's own lines (follow-up, quiet days, boss, drift, rules) stay short")
    func koeVoice() {
        var state = Self.longState()
        let boss = Self.boss
        let commitment = state.commitments[0]
        let lines: [(String, String)] = [
            ("follow-up, short reason", KoeVoice.followUp(on: commitment, reason: "meetings")),
            ("follow-up, long reason", KoeVoice.followUp(on: commitment, reason: "I kept rewriting the first paragraph all afternoon")),
            ("quiet days", KoeVoice.silence(Self.game, direction: Self.direction)),
            ("quiet days, no stakes", KoeVoice.silence(Game(), direction: Self.direction)),
            ("hidden goal", KoeVoice.hiddenGoal(commitment)),
            ("off boss", KoeVoice.offBoss(boss)),
            ("strong week", KoeVoice.strongWeek(done: 7)),
            ("long drift", KoeVoice.longDrift(Self.game)),
            ("shrink", KoeVoice.shrink(commitment, misses: 4)),
            ("weekly review", KoeVoice.weeklyReview(boss, in: state, today: day(2026, 12, 2), calendar: utc)),
            ("boss over", KoeVoice.bossOver(boss, in: state)),
            (
                "rule check",
                KoeVoice.ruleCheck(Rule(text: "No phone in the bedroom after ten, and no email before I've written for an hour"))
            ),
            ("morning notification", KoeVoice.morningBody(
                open: state.commitments.map { Agenda.Item(commitment: $0, missedInARow: 0, answeredToday: nil, isOverdue: false) },
                game: Self.game
            )),
            ("evening notification", KoeVoice.eveningBody(game: Self.game)),
        ] + KoeVoice.interruptPrompts.map { prompt in
            ("interrupt \(prompt.id)", KoeVoice.interrupt(prompt, game: Self.game, direction: Self.direction))
        }
        for (label, text) in lines {
            Self.expectWithinBudget(text, label)
        }
        state.commitments.removeAll()
        Self.expectWithinBudget(CoachEngine.nextMoveReply(in: state, at: at(2026, 12, 2, 14), calendar: utc), "next move, nothing left")
    }

    @Test("To-do rows fit one line: at most 6 words, about 32 characters, cut at a whole word")
    func rowTitles() {
        for title in Self.longTitles {
            let commitment = Commitment(title: title, schedule: .daily, checkInTime: TimeOfDay(hour: 9), createdAt: at(2026, 11, 20))
            let row = commitment.rowTitle
            #expect(row.split(separator: " ").count <= 6, "\(row)")
            #expect(row.count <= 33, "\(row) is \(row.count) characters")
            #expect(title.hasPrefix(String(row.dropLast())), "\(row) is not cut at a whole word")
        }
    }

    @Test("Short names are at most 4 words and never end on a little word")
    func shortNames() {
        let danglers: Set = ["a", "an", "the", "of", "to", "for", "and", "or", "with", "my", "your", "in", "on", "at", "by", "from", "into"]
        let inputs = Self.longTitles + [
            Self.direction.yearGoal, Self.direction.currentFocus, Self.boss.title,
            "Leave the job and go full time on my own work",
            "Secure a customer-facing role at a company I admire",
            "An angel investor writing my own checks by 2030",
            "Become the kind of person who",
            "Ship",
        ]
        for input in inputs {
            let name = ShortName.make(input)
            let parts = name.split(separator: " ")
            #expect(parts.count <= 4, "\(name) has \(parts.count) words")
            #expect(!name.isEmpty)
            if parts.count > 1, let last = parts.last {
                #expect(!danglers.contains(last.lowercased()), "\(name) ends on \(last)")
            }
        }
    }
}
