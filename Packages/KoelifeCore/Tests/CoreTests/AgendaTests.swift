import Core
import Foundation
import Testing

@Suite("Agenda")
struct AgendaTests {
    @Test("Weekday schedules skip the weekend")
    func weekdays() {
        #expect(Schedule.weekdays.isDue(on: day(2026, 12, 4), calendar: utc)) // Fri
        #expect(!Schedule.weekdays.isDue(on: day(2026, 12, 5), calendar: utc)) // Sat
    }

    @Test("Monthly asks on its day, or the last day of a short month")
    func monthlySchedule() {
        #expect(Schedule.monthly(day: 5).isDue(on: day(2026, 12, 5), calendar: utc))
        #expect(!Schedule.monthly(day: 5).isDue(on: day(2026, 12, 6), calendar: utc))
        #expect(Schedule.monthly(day: 31).isDue(on: day(2027, 2, 28), calendar: utc))
        #expect(!Schedule.monthly(day: 31).isDue(on: day(2027, 2, 27), calendar: utc))
    }

    @Test("A habit added after its check-in time starts tomorrow")
    func lateHabitStartsTomorrow() {
        var late = Commitment(title: "Write", schedule: .daily, createdAt: at(2026, 12, 2, 18))
        late.checkInTime = TimeOfDay(hour: 7)
        var early = Commitment(title: "Read", schedule: .daily, createdAt: at(2026, 12, 2, 6))
        early.checkInTime = TimeOfDay(hour: 7)
        let once = Commitment(title: "Apply", schedule: .once(due: day(2026, 12, 2)), createdAt: at(2026, 12, 2, 18))
        let state = started([late, early, once])
        let today = Agenda.items(for: day(2026, 12, 2), in: state, calendar: utc).map(\.commitment.title)
        #expect(today == ["Read", "Apply"])
        #expect(Agenda.items(for: day(2026, 12, 3), in: state, calendar: utc).map(\.commitment.title).contains("Write"))
        // The skipped first evening isn't a miss.
        #expect(Agenda.missedInARow(late, before: day(2026, 12, 3), calendar: utc) == 0)
    }

    @Test("One-off shows from its due date until done, and is overdue after")
    func oneOff() {
        let apply = Commitment(title: "Apply", schedule: .once(due: day(2026, 12, 4)), createdAt: at(2026, 12, 1))
        let state = started([apply])
        #expect(Agenda.items(for: day(2026, 12, 3), in: state, calendar: utc).isEmpty)
        #expect(Agenda.items(for: day(2026, 12, 4), in: state, calendar: utc).first?.isOverdue == false)
        #expect(Agenda.items(for: day(2026, 12, 6), in: state, calendar: utc).first?.isOverdue == true)
    }

    @Test("Done finishes a one-off; recurring keeps going; drop stops both")
    func record() {
        let once = Commitment(title: "Apply", createdAt: at(2026, 12, 1))
        let daily = Commitment(title: "Write", schedule: .daily, createdAt: at(2026, 12, 1))
        var state = started([once, daily])
        Agenda.record(.done, for: once.id, on: day(2026, 12, 2), at: at(2026, 12, 2), in: &state)
        Agenda.record(.done, for: daily.id, on: day(2026, 12, 2), at: at(2026, 12, 2), in: &state)
        #expect(state.commitment(once.id)?.status == .done)
        #expect(state.commitment(daily.id)?.status == .active)
        Agenda.record(.dropped, for: daily.id, on: day(2026, 12, 3), at: at(2026, 12, 3), in: &state)
        #expect(state.commitment(daily.id)?.status == .dropped)
    }

    @Test("Answering twice on a day keeps only the latest answer")
    func reanswer() {
        let daily = Commitment(title: "Write", schedule: .daily, createdAt: at(2026, 12, 1))
        var state = started([daily])
        Agenda.record(.notToday, for: daily.id, on: day(2026, 12, 2), at: at(2026, 12, 2), in: &state)
        Agenda.record(.done, for: daily.id, on: day(2026, 12, 2), at: at(2026, 12, 2, 20), in: &state)
        #expect(state.commitment(daily.id)?.history.count == 1)
        #expect(state.commitment(daily.id)?.history.first?.outcome == .done)
    }

    @Test("Misses in a row and streaks")
    func missesAndStreaks() {
        var daily = Commitment(title: "Write", schedule: .daily, createdAt: at(2026, 11, 25))
        daily.history = [
            CheckIn(day: day(2026, 11, 26), outcome: .done, at: at(2026, 11, 26)),
            CheckIn(day: day(2026, 11, 27), outcome: .done, at: at(2026, 11, 27)),
            CheckIn(day: day(2026, 11, 28), outcome: .notToday, at: at(2026, 11, 28)),
        ]
        // 29, 30, 1 unanswered + 28 not today = 4 misses before Dec 2.
        #expect(Agenda.missedInARow(daily, before: day(2026, 12, 2), calendar: utc) == 4)
        #expect(Agenda.streak(daily, today: day(2026, 11, 27), calendar: utc) == 2)
        #expect(Agenda.streak(daily, today: day(2026, 11, 28), calendar: utc) == 2) // today not done yet: count from yesterday
        #expect(Agenda.streak(daily, today: day(2026, 11, 29), calendar: utc) == 0)
    }

    @Test("Follow-ups are due items whose check-in time has passed")
    func followUps() {
        let morning = Commitment(title: "Write", schedule: .daily, checkInTime: TimeOfDay(hour: 9), createdAt: at(2026, 12, 1))
        let evening = Commitment(title: "Apply", checkInTime: TimeOfDay(hour: 18), createdAt: at(2026, 12, 1))
        let state = started([morning, evening])
        let ids = Agenda.followUps(at: at(2026, 12, 2, 12), in: state, calendar: utc).map(\.commitment.id)
        #expect(ids == [morning.id])
    }

    @Test("Check-in wording")
    func voice() {
        let job = Commitment(title: "Apply for the Stripe job", createdAt: at(2026, 12, 1))
        let write = Commitment(title: "Write 500 words", schedule: .daily, createdAt: at(2026, 12, 1))
        let fresh = Agenda.Item(commitment: job, missedInARow: 0, answeredToday: nil, isOverdue: false)
        let habit = Agenda.Item(commitment: write, missedInARow: 0, answeredToday: nil, isOverdue: false)
        let stuck = Agenda.Item(commitment: write, missedInARow: 4, answeredToday: nil, isOverdue: false)
        #expect(CheckInVoice.question(for: fresh) == "Did you apply for the Stripe job?")
        #expect(CheckInVoice.question(for: habit) == "Did you write 500 words today?")
        #expect(CheckInVoice.question(for: stuck) == "\"Write 500 words\" slipped 4 days. What's in the way?")
    }

    @Test("Acronyms keep their case")
    func acronym() {
        let exam = Commitment(title: "AWS cert exam", createdAt: at(2026, 12, 1))
        let item = Agenda.Item(commitment: exam, missedInARow: 0, answeredToday: nil, isOverdue: false)
        #expect(CheckInVoice.question(for: item) == "Did you AWS cert exam?")
    }

    @Test("Tomorrow on a Friday weekday commitment still asks on Saturday, then back to weekdays")
    func tomorrowOverridesSchedule() {
        let commitment = Commitment(
            title: "Write", schedule: .weekdays, createdAt: at(2026, 11, 30),
            history: [CheckIn(day: day(2026, 12, 4), outcome: .notToday, at: at(2026, 12, 4, 20))]
        )
        let state = started([commitment])
        #expect(Agenda.items(for: day(2026, 12, 5), in: state, calendar: utc).map(\.id) == [commitment.id])
        #expect(Agenda.items(for: day(2026, 12, 6), in: state, calendar: utc).isEmpty)
    }

    @Test("Dropping a habit after doing it today keeps today's Done")
    func dropKeepsTodaysDone() {
        let habit = Commitment(title: "Write", schedule: .daily, createdAt: at(2026, 12, 1))
        var state = started([habit])
        let today = day(2026, 12, 2)
        Agenda.record(.done, for: habit.id, on: today, at: at(2026, 12, 2, 9), in: &state)
        Agenda.record(.dropped, for: habit.id, on: today, at: at(2026, 12, 2, 10), in: &state)
        #expect(state.commitment(habit.id)?.status == .dropped)
        #expect(state.commitment(habit.id)?.history.map(\.outcome) == [.done])
    }
}
