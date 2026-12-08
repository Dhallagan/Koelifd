import Foundation

/// Loads and saves the whole state.
public protocol LifeRepository: Sendable {
    func load() async throws -> LifeState
    func save(_ state: LifeState) async throws
}

/// Injected time source so logic can be tested with a fixed clock.
public protocol DateProviding: Sendable {
    var now: Date { get }
    var calendar: Calendar { get }
}

public struct SystemClock: DateProviding {
    public init() {}
    public var now: Date {
        Date()
    }

    public var calendar: Calendar {
        .current
    }
}

public struct FixedClock: DateProviding {
    public var now: Date
    public var calendar: Calendar

    public init(_ now: Date, calendar: Calendar = .current) {
        self.now = now
        self.calendar = calendar
    }
}

/// A local notification the app wants scheduled.
public struct PlannedNotification: Sendable, Equatable {
    public enum Category: String, Sendable {
        /// Has Done / Tomorrow / Drop actions.
        case checkIn = "koelife.checkin"
        /// Reset-day interrupt question; opens the answer sheet.
        case interrupt = "koelife.interrupt"
        /// Morning briefing / evening review; opens the coach.
        case coach = "koelife.coach"
    }

    public let id: String
    public let category: Category
    public let title: String
    public let body: String
    public let date: Date
    /// Commitment ID for check-ins, prompt ID for interrupts.
    public let reference: String

    public init(id: String, category: Category, title: String, body: String, date: Date, reference: String = "") {
        self.id = id
        self.category = category
        self.title = title
        self.body = body
        self.date = date
        self.reference = reference
    }
}

/// Schedules local notifications. The app replaces the whole plan whenever state changes.
public protocol NotificationScheduling: Sendable {
    func requestAuthorization() async -> Bool
    func replaceAll(with plan: [PlannedNotification]) async
}

public enum NotificationPlanner {
    /// iOS keeps at most 64 pending notifications per app; stay under it.
    public static let limit = 60

    /// Check-ins for the next `days` days plus the daily briefing and review. Two weeks ahead so a
    /// commitment due Friday is asked about even if the app isn't opened before then; every launch,
    /// foreground and answer replaces the plan, which tops it back up.
    /// Check-ins win the 64-request budget over the briefing and review.
    /// Check-ins name the commitment ("Did you apply to Stripe?"), a product decision so they can be
    /// answered from the notification. Journal answers, reasons and notes are never included.
    public static func plan(for state: LifeState, from now: Date, days: Int = 14, calendar: Calendar = .current) -> [PlannedNotification] {
        // A full reset under way after the 60-second jump still sends its autopilot checks (spec 0003).
        let interrupts = resetPlan(for: state, from: now)
        guard state.hasStarted else { return interrupts }
        var result: [PlannedNotification] = []
        let today = DayKey(now, calendar: calendar)
        for offset in 0 ..< days {
            let day = today.adding(days: offset, calendar: calendar)
            let briefing = state.settings.morningBriefing.on(day, calendar: calendar)
            if briefing > now {
                result.append(PlannedNotification(
                    id: "brief-\(day.id)", category: .coach, title: "Koe",
                    body: "Morning. Here's what you said you'd do today.", date: briefing
                ))
            }
            for item in Agenda.items(for: day, in: state, calendar: calendar) where item.answeredToday == nil {
                let date = item.commitment.checkInTime.on(day, calendar: calendar)
                guard date > now else { continue }
                result.append(PlannedNotification(
                    id: "check-\(item.commitment.id)-\(day.id)", category: .checkIn, title: "Koe",
                    body: CheckInVoice.question(for: item), date: date, reference: item.commitment.id.uuidString
                ))
            }
            let review = state.settings.eveningReview.on(day, calendar: calendar)
            if review > now {
                result.append(PlannedNotification(
                    id: "review-\(day.id)", category: .coach, title: "Two futures",
                    body: "Which life did today vote for? Take a look.", date: review
                ))
            }
        }
        let byDate: (PlannedNotification, PlannedNotification) -> Bool = { $0.date < $1.date }
        let checkIns = result.filter { $0.category == .checkIn }.sorted(by: byDate).prefix(limit - interrupts.count)
        let coach = result.filter { $0.category != .checkIn }.sorted(by: byDate).prefix(limit - interrupts.count - checkIns.count)
        return (interrupts + Array(checkIns) + Array(coach)).sorted(by: byDate)
    }

    /// During reset day: the interrupt questions at the planned times.
    static func resetPlan(for state: LifeState, from now: Date) -> [PlannedNotification] {
        // A reset set aside for the jump sends nothing until it's opened again from the coach.
        guard let reset = state.reset, reset.phase == .day, reset.setAsideAt == nil else { return [] }
        return zip(reset.interruptTimes, Prompts.interrupts).compactMap { date, prompt in
            guard date > now, reset.interruptAnswers[prompt.id] == nil else { return nil }
            return PlannedNotification(
                id: "interrupt-\(prompt.id)", category: .interrupt, title: "Interrupt",
                body: prompt.text, date: date, reference: prompt.id
            )
        }
    }

    /// Spreads `count` interrupt times evenly across [start, end).
    public static func interruptTimes(count: Int, start: Date, end: Date) -> [Date] {
        let count = min(count, Prompts.interrupts.count)
        guard count > 0, end > start else { return [] }
        let step = end.timeIntervalSince(start) / Double(count)
        return (0 ..< count).map { start.addingTimeInterval(step * (Double($0) + 0.5)) }
    }
}
