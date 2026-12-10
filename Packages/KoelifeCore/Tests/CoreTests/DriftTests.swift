import Core
import Foundation
import Testing

@Suite("Drift off autopilot")
struct DriftTests {
    /// A daily habit made on Dec 1 (check-in 7am, so Dec 1 counts) with the given answers per day.
    private func habit(_ answers: [(Int, Outcome)], title: String = "Write") -> Commitment {
        var habit = Commitment(title: title, schedule: .daily, createdAt: at(2026, 12, 1, 6))
        habit.checkInTime = TimeOfDay(hour: 7)
        for (dayOfMonth, outcome) in answers {
            habit.history.append(CheckIn(day: day(2026, 12, dayOfMonth), outcome: outcome, at: at(2026, 12, dayOfMonth, 8)))
        }
        return habit
    }

    @Test("Nothing to measure before anything starts")
    func empty() {
        #expect(Drift.make(started(), today: day(2026, 12, 5), calendar: utc) == nil)
    }

    @Test("Kept is a point up, Tomorrow and missed days a point down, drops don't count")
    func score() throws {
        // Dec 1 done, Dec 2 Tomorrow, Dec 3 nothing (missed), Dec 4 done, Dec 5 (today) open.
        let write = habit([(1, .done), (2, .notToday), (4, .done)])
        var dropped = Commitment(title: "Read", schedule: .daily, createdAt: at(2026, 12, 1, 6))
        dropped.checkInTime = TimeOfDay(hour: 7)
        dropped.history = [CheckIn(day: day(2026, 12, 1), outcome: .dropped, at: at(2026, 12, 1, 8))]
        dropped.status = .dropped
        dropped.endedAt = at(2026, 12, 1, 8)
        let drift = try #require(Drift.make(started([write, dropped]), today: day(2026, 12, 5), calendar: utc))
        #expect(drift.startedOn == day(2026, 12, 1))
        #expect(drift.days.map(\.net) == [1, -1, -1, 1, 0])
        #expect(drift.days.map(\.total) == [1, 0, -1, 0, 0])
        #expect(drift.score == 0)
        #expect(drift.days[2].isSlip)
        #expect(!drift.days[4].isSlip) // today's open one isn't missed yet
    }

    @Test("On track this week counts days with more kept than slipped")
    func onTrack() throws {
        let write = habit((1 ... 9).map { ($0, $0 == 6 ? .notToday : .done) })
        let drift = try #require(Drift.make(started([write]), today: day(2026, 12, 9), calendar: utc))
        #expect(drift.score == 7)
        let week = drift.onTrackThisWeek
        #expect(week.on == 6)
        #expect(week.of == 7)
        #expect(drift.projected(daysAhead: 0) == 7)
        #expect(drift.projected(daysAhead: 9) > 7)
    }

    @Test("The start is the reset when it came first")
    func startsAtReset() {
        var state = started([habit([])])
        state.reset = ResetSession(startedAt: at(2026, 11, 28), finishedAt: at(2026, 11, 28, 20))
        #expect(Drift.startDay(of: state, calendar: utc) == day(2026, 11, 28))
    }

    @Test("What should I do now: a boss quest first, then the soonest")
    func nextMove() {
        var early = Commitment(title: "Call mom", schedule: .daily, createdAt: at(2026, 12, 1, 6))
        early.checkInTime = TimeOfDay(hour: 9)
        var quest = Commitment(title: "Portfolio case study", schedule: .daily, createdAt: at(2026, 12, 1, 6))
        quest.checkInTime = TimeOfDay(hour: 18)
        var state = started([early, quest])
        let now = at(2026, 12, 5, 8)
        #expect(CoachEngine.nextMove(in: state, at: now, calendar: utc)?.commitment.title == "Call mom")
        state.koe.game.boss = BossFight(
            title: "Finish the portfolio", startsOn: day(2026, 12, 1), endsOn: day(2026, 12, 31), quests: [quest.id]
        )
        #expect(CoachEngine.nextMove(in: state, at: now, calendar: utc)?.commitment.title == "Portfolio case study")
        CoachEngine.askNextMove(in: &state, at: now, calendar: utc)
        #expect(state.thread.suffix(2).map(\.author) == [.user, .coach])
        #expect(state.thread.last?.text == "Portfolio case study. It moves the boss fight.")
    }

    @Test("Nothing left today says so")
    func nothingLeft() {
        let state = started()
        #expect(CoachEngine.nextMove(in: state, at: at(2026, 12, 5), calendar: utc) == nil)
        #expect(CoachEngine.nextMoveReply(in: state, at: at(2026, 12, 5), calendar: utc).hasPrefix("Nothing left today"))
    }

    @Test("Boss progress counts days with a quest done")
    func bossDays() {
        let quest = habit([(1, .done), (2, .done), (2, .done), (4, .notToday)], title: "Portfolio")
        let boss = BossFight(title: "Ship it", startsOn: day(2026, 12, 1), endsOn: day(2026, 12, 31), quests: [quest.id])
        let record = GameRules.daysHit(boss, in: started([quest]), through: day(2026, 12, 4), calendar: utc)
        #expect(record.hit == 2)
        #expect(record.elapsed == 4)
    }

    @Test("The score keeps counting past the chart's window")
    func longHistory() throws {
        var write = Commitment(title: "Write", schedule: .daily, createdAt: at(2025, 1, 1, 6))
        write.checkInTime = TimeOfDay(hour: 7)
        var cursor = day(2025, 1, 1)
        let today = day(2026, 12, 9)
        while cursor <= today {
            write.history.append(CheckIn(day: cursor, outcome: .done, at: cursor.date(calendar: utc)))
            cursor = cursor.adding(days: 1, calendar: utc)
        }
        let drift = try #require(Drift.make(started([write]), today: today, calendar: utc))
        #expect(drift.days.count == Drift.maxDays)
        #expect(drift.score == write.history.count)
    }

    @Test("A one-off missed Monday and done Wednesday still shows as missed on Monday")
    func missedThenDone() {
        var apply = Commitment(title: "Apply", schedule: .once(due: day(2026, 12, 7)), createdAt: at(2026, 12, 1))
        apply.history = [CheckIn(day: day(2026, 12, 9), outcome: .done, at: at(2026, 12, 9, 18))]
        apply.status = .done
        apply.endedAt = at(2026, 12, 9, 18)
        let state = started([apply])
        #expect(Drift.missed(on: day(2026, 12, 7), in: state, calendar: utc).map(\.title) == ["Apply"])
        #expect(Drift.missed(on: day(2026, 12, 9), in: state, calendar: utc).isEmpty)
        #expect(Drift.missed(on: day(2026, 12, 6), in: state, calendar: utc).isEmpty)
    }
}
