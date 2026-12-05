import Core
import Foundation
import Testing

/// Editing a path never rewrites what earlier days looked like.
@Suite("Path history")
struct PathHistoryTests {
    @Test("Rescheduling a step that already came due keeps earlier days' pies")
    func rescheduleKeepsPastPies() throws {
        var state = started()
        let path = PathMap(
            destination: "Hedge fund CTO",
            startingPoint: "Engineer",
            jumps: [
                .init(title: "Apply to a fund", firstStep: "Submit application today at 6pm"),
                .init(title: "Lead the platform team"),
            ],
            createdAt: at(2026, 12, 1)
        )
        PathPlanner.set(path, in: &state, at: at(2026, 12, 1, 9), calendar: utc)
        let first = try #require(state.path?.current?.commitmentID)
        let before = TwoFutures.on(day(2026, 12, 1), in: state, calendar: utc)
        #expect(before.open == 1)
        var edited = try #require(state.path)
        edited.jumps[0].firstStep = "Submit application in 3 days at 6pm"
        PathPlanner.set(edited, in: &state, at: at(2026, 12, 2, 9), calendar: utc)
        #expect(TwoFutures.on(day(2026, 12, 1), in: state, calendar: utc) == before)
        let next = try #require(state.path?.current?.commitmentID)
        #expect(next != first)
        #expect(state.commitment(next)?.status == .active)
        #expect(state.commitment(first)?.status == .dropped)
    }

    @Test("Moving a habit's check-in time doesn't make its first day count after the fact")
    func timeEditKeepsPastPies() throws {
        var state = started()
        let path = PathMap(
            destination: "Runner",
            startingPoint: "",
            jumps: [.init(title: "Run a 10k", firstStep: "Run every day at 7am"), .init(title: "Race")],
            createdAt: at(2026, 12, 1)
        )
        PathPlanner.set(path, in: &state, at: at(2026, 12, 1, 18), calendar: utc)
        let before = TwoFutures.on(day(2026, 12, 1), in: state, calendar: utc)
        var edited = try #require(state.path)
        edited.jumps[0].firstStep = "Run every day at 9pm"
        PathPlanner.set(edited, in: &state, at: at(2026, 12, 2, 9), calendar: utc)
        #expect(TwoFutures.on(day(2026, 12, 1), in: state, calendar: utc) == before)
    }

    @Test("Making a jump that borrows a habit answers only today's card")
    func borrowedHabitKeepsOlderCards() throws {
        var state = started()
        let habit = Commitment(title: "Read 10 pages", schedule: .daily, createdAt: at(2026, 11, 30))
        state.commitments.append(habit)
        state.thread.append(ThreadMessage(
            at: at(2026, 12, 1, 20), author: .coach, text: "Did you read?",
            kind: .checkIn(commitmentID: habit.id, day: day(2026, 12, 1), answer: nil)
        ))
        state.thread.append(ThreadMessage(
            at: at(2026, 12, 2, 20), author: .coach, text: "Did you read?",
            kind: .checkIn(commitmentID: habit.id, day: day(2026, 12, 2), answer: nil)
        ))
        let path = PathMap(
            destination: "Writer", startingPoint: "",
            jumps: [.init(title: "Read widely", firstStep: "Read 10 pages"), .init(title: "Publish")],
            createdAt: at(2026, 12, 1)
        )
        PathPlanner.set(path, in: &state, at: at(2026, 12, 1, 9), calendar: utc)
        let jump = try #require(state.path?.current)
        #expect(jump.commitmentID == habit.id)
        PathPlanner.complete(jump.id, in: &state, at: at(2026, 12, 2, 21), calendar: utc)
        let answers = state.thread.compactMap { message -> Outcome?? in
            guard case let .checkIn(_, _, answer) = message.kind else { return nil }
            return answer
        }
        #expect(answers == [nil, .done])
    }
}
