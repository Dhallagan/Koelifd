import Core
import Foundation
import Testing

@Suite("Old you vs new you")
struct TrajectoryTests {
    private func path(doneFirst: Bool) -> PathMap {
        PathMap(
            destination: "Angel investor",
            jumps: [
                .init(title: "Learn angel deals", doneAt: doneFirst ? at(2026, 11, 28) : nil),
                .init(title: "Join a syndicate"),
                .init(title: "First $5k check"),
                .init(title: "Angel investor"),
            ],
            createdAt: at(2026, 11, 20)
        )
    }

    /// A daily habit created a month ago, answered for the last 14 days: `keptDays` of them Done.
    private func state(keptDays: Int, doneFirst: Bool = true) -> LifeState {
        var habit = Commitment(title: "Write", schedule: .daily, createdAt: at(2026, 11, 1))
        for offset in 1 ... 14 {
            let date = at(2026, 12, 5).addingTimeInterval(Double(-offset) * 86400)
            let outcome: Outcome = offset <= keptDays ? .done : .notToday
            habit.history.append(CheckIn(day: DayKey(date, calendar: utc), outcome: outcome, at: date))
        }
        habit.history.sort { $0.at < $1.at }
        var state = started([habit])
        state.path = path(doneFirst: doneFirst)
        return state
    }

    @Test("No path, no chart")
    func noPath() {
        #expect(Trajectory.make(started(), at: at(2026, 12, 5), horizon: .year, calendar: utc) == nil)
    }

    @Test("The pace comes from the last two weeks of answers")
    func pace() throws {
        let trajectory = try #require(Trajectory.make(state(keptDays: 7), at: at(2026, 12, 5), horizon: .year, calendar: utc))
        #expect(trajectory.kept == 7)
        #expect(trajectory.asked == 14)
        #expect(trajectory.keepRate == 0.5)
    }

    @Test("Keeping more commitments lands every jump sooner")
    func fasterWhenKept() throws {
        let now = at(2026, 12, 5)
        let steady = try #require(Trajectory.make(state(keptDays: 12), at: now, horizon: .fiveYears, calendar: utc))
        let slipping = try #require(Trajectory.make(state(keptDays: 4), at: now, horizon: .fiveYears, calendar: utc))
        #expect(steady.projected.count == 3)
        for (fast, slow) in zip(steady.projected, slipping.projected) {
            #expect(fast.date < slow.date)
        }
    }

    @Test("Later jumps come faster (momentum compounds)")
    func compounding() throws {
        let trajectory = try #require(Trajectory.make(state(keptDays: 10), at: at(2026, 12, 5), horizon: .fiveYears, calendar: utc))
        let dates = trajectory.projected.map(\.date)
        let gaps = zip(dates.dropFirst(), dates).map { $0.timeIntervalSince($1) }
        #expect(gaps.count == 2)
        #expect(gaps[1] < gaps[0])
    }

    @Test("New you climbs to the destination; old you drifts below where you are")
    func twoLines() throws {
        let trajectory = try #require(Trajectory.make(state(keptDays: 12), at: at(2026, 12, 5), horizon: .fiveYears, calendar: utc))
        let start = try #require(trajectory.newYou.first?.level)
        #expect(trajectory.newYou.last?.level == 4)
        #expect(try #require(trajectory.oldYou.last?.level) < start)
        #expect(trajectory.newYou.map(\.date) == trajectory.oldYou.map(\.date))
        // Never goes backwards.
        for (lhs, rhs) in zip(trajectory.newYou, trajectory.newYou.dropFirst()) {
            #expect(rhs.level >= lhs.level)
        }
    }

    @Test("The record shows made jumps and kept commitments; the chart shows jumps in its window")
    func milestones() throws {
        let trajectory = try #require(Trajectory.make(state(keptDays: 12), at: at(2026, 12, 5), horizon: .threeMonths, calendar: utc))
        let done = trajectory.milestones.filter(\.isDone)
        #expect(done.map(\.title) == ["Learn angel deals"])
        #expect(trajectory.milestones.allSatisfy { $0.date <= trajectory.end })
        #expect(try #require(trajectory.past.last?.level) > 1) // one jump plus kept days since
        #expect(try #require(trajectory.past.last?.level) < 2)
        let five = try #require(Trajectory.make(state(keptDays: 12), at: at(2026, 12, 5), horizon: .fiveYears, calendar: utc))
        #expect(five.milestones.last?.isDestination == true)
    }

    @Test("With no answers yet it uses an even pace")
    func noAnswers() throws {
        var fresh = started()
        fresh.path = path(doneFirst: false)
        let trajectory = try #require(Trajectory.make(fresh, at: at(2026, 12, 5), horizon: .year, calendar: utc))
        #expect(trajectory.keepRate == nil)
        #expect(trajectory.projected.count == 4)
        #expect(trajectory.past.last?.level == 0)
    }
}
