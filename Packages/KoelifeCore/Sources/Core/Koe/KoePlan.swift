import Foundation

/// Turns Koe's schedules into lock-screen notifications (and the server's push list), so Koe
/// reaches out even when the app is never opened. Same budget and quiet hours as the thread.
public enum KoePlan {
    /// What wins the daily budget first.
    static func rank(_ task: AgentSchedule.Job) -> Int {
        switch task {
        case .bossOver: 0
        case .followUp: 1
        case .silenceCheck: 2
        case .weeklyReview: 3
        case .ruleCheck: 4
        case .interrupt: 5
        }
    }

    /// Koe's upcoming messages for the next `days` days, within each day's budget.
    public static func upcoming(for state: LifeState, from now: Date, days: Int = 3, calendar: Calendar) -> [AgentSchedule] {
        guard state.hasStarted, !state.koe.policy.paused else { return [] }
        let today = DayKey(now, calendar: calendar)
        let budget = KoeRuntime.todaysBudget(state, today: today, calendar: calendar)
        // From yesterday: quiet hours can push an evening message past midnight. Each message
        // counts against the day it is actually delivered, after quiet hours moved it.
        let pending = (-1 ..< days)
            .flatMap { KoeClock.schedules(for: today.adding(days: $0, calendar: calendar), in: state, calendar: calendar) }
            .filter { !state.koe.delivered.contains($0.id) }
        let byDay = Dictionary(grouping: pending) { DayKey($0.fireAt, calendar: calendar) }
        var result: [AgentSchedule] = []
        for offset in 0 ..< days {
            let day = today.adding(days: offset, calendar: calendar)
            let all = byDay[day] ?? []
            // The budget counts the whole day, already-sent ones included, so the plan matches the thread.
            let left = max(offset == 0 ? budget - state.koe.sent(on: day) : budget, 0)
            // A boss fight's end asks for a decision, so like its proposal in the thread it is
            // outside the budget: messages delivered earlier in the day can't push it out.
            let decisions = all.filter(\.isDecision)
            let chosen = all.filter { !$0.isDecision }
                .sorted { (rank($0.task), $0.fireAt) < (rank($1.task), $1.fireAt) }
                .prefix(left)
            result += (decisions + chosen).filter { $0.fireAt > now }
        }
        return result.sorted { $0.fireAt < $1.fireAt }
    }

    public static func notifications(for state: LifeState, from now: Date, days: Int = 3, calendar: Calendar) -> [PlannedNotification] {
        upcoming(for: state, from: now, days: days, calendar: calendar).map { schedule in
            PlannedNotification(
                id: schedule.id, category: .koe, title: schedule.isInterrupt ? "Interrupt" : "Koe", body: schedule.text,
                date: schedule.fireAt, reference: schedule.id
            )
        }
    }

    /// Whether this schedule may be sent by the server. Follow-ups quote the person's own reason
    /// for a slip, so they always stay on the phone as local notifications.
    public static func mayLeaveDevice(_ schedule: AgentSchedule) -> Bool {
        if case .followUp = schedule.task {
            return false
        }
        return true
    }
}

public extension AgentSchedule {
    var isDecision: Bool {
        if case .bossOver = task {
            return true
        }
        return false
    }
}
