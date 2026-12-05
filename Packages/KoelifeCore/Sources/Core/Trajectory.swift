import Foundation

/// Old you vs new you: where your path leads at the pace you're keeping commitments, against where
/// autopilot takes you. Levels are measured in jumps (0 = where you started, N = the destination).
///
/// It is an estimate, not a promise, and the app says so: the pace comes from the last two weeks of
/// answers, and each jump is assumed to come a little faster than the one before (momentum compounds).
public struct Trajectory: Sendable, Equatable {
    public enum Horizon: Int, CaseIterable, Sendable, Identifiable {
        case threeMonths = 3
        case year = 12
        case fiveYears = 60

        public var id: Int {
            rawValue
        }
    }

    public struct Point: Sendable, Equatable {
        public let date: Date
        public let level: Double

        public init(date: Date, level: Double) {
            self.date = date
            self.level = level
        }
    }

    /// A jump on the chart: done ones on your record, the rest where your pace puts them.
    public struct Milestone: Sendable, Equatable, Identifiable {
        public let id: UUID
        public let title: String
        public let date: Date
        public let level: Double
        public let isDone: Bool
        /// The last jump: arriving at the destination.
        public let isDestination: Bool
    }

    /// When a jump not made yet lands at this pace.
    public struct Landing: Sendable, Equatable, Identifiable {
        public let id: UUID
        public let title: String
        public let date: Date
    }

    /// Weeks a jump takes when every commitment is kept. A slower pace stretches it.
    public static let weeksPerJumpAtFullPace = 6.0
    /// Each later jump takes this share of the one before: skills and momentum compound.
    public static let momentum = 0.85
    /// How far autopilot drifts back per year, in jumps.
    public static let driftPerYear = 0.25
    /// Each kept commitment moves you this far toward the next jump on your record.
    static let stepPerKept = 0.1
    /// The pace used before there are any answers.
    public static let defaultPace = 0.5
    /// Days of answers before today that set the pace (today counts once answered).
    public static let paceWindow = 14

    public let start: Date
    public let today: Date
    public let end: Date
    /// Your real record, weekly up to today.
    public let past: [Point]
    /// Where keeping it up leads, from today to `end`.
    public let newYou: [Point]
    /// Where autopilot leads, on the same dates as `newYou`.
    public let oldYou: [Point]
    public let milestones: [Milestone]
    /// Share of asked commitments kept over the last two weeks; nil before any were asked.
    public let keepRate: Double?
    /// Kept and asked over the same window, for "kept 5 of 7".
    public let kept: Int
    public let asked: Int
    /// When each remaining jump lands at this pace, including any past `end`.
    public let projected: [Landing]
    public let jumpCount: Int

    /// The trajectory for the current path, or nil when there is no path with jumps yet.
    public static func make(
        _ state: LifeState, at now: Date, horizon: Horizon, calendar: Calendar = .current
    ) -> Self? {
        guard let path = state.path, !path.jumps.isEmpty else { return nil }
        let todayKey = DayKey(now, calendar: calendar)
        let day = 86400.0
        let horizonDays = Double(horizon.rawValue) * 30.4
        // A little of the past for context: about an eighth of the chart, at least three weeks.
        let lookBack = max(21, (horizonDays * 0.12).rounded())
        let start = now.addingTimeInterval(-lookBack * day)
        let end = now.addingTimeInterval(horizonDays * day)

        let (kept, asked) = answers(state, today: todayKey, calendar: calendar)
        let keepRate = asked == 0 ? nil : Double(kept) / Double(asked)
        let pace = max(keepRate ?? defaultPace, 0.1)

        let level = { (date: Date) in record(state, path: path, at: date) }
        var past: [Point] = []
        var cursor = start
        while cursor < now {
            past.append(Point(date: cursor, level: level(cursor)))
            cursor = cursor.addingTimeInterval(7 * day)
        }
        let now0 = level(now)
        past.append(Point(date: now, level: now0))

        // Where each remaining jump lands: the first takes what's left of it, later ones come faster.
        let weeksPerJump = weeksPerJumpAtFullPace / pace
        var projected: [Landing] = []
        var anchors = [Point(date: now, level: now0)]
        var at = now
        let remaining = path.jumps.filter { !$0.isDone }
        for (index, jump) in remaining.enumerated() {
            let share = index == 0 ? max(0.1, 1 - (now0 - Double(path.doneCount))) : 1
            at = at.addingTimeInterval(weeksPerJump * pow(momentum, Double(index)) * share * 7 * day)
            projected.append(Landing(id: jump.id, title: jump.title, date: at))
            anchors.append(Point(date: at, level: Double(path.doneCount + index + 1)))
        }

        let (newYou, oldYou) = lines(from: now, to: end, anchors: anchors, start: now0)

        let milestones = marks(path, window: start ... end, projected: projected, anchors: anchors, record: level)

        return Self(
            start: start, today: now, end: end, past: past, newYou: newYou, oldYou: oldYou,
            milestones: milestones, keepRate: keepRate, kept: kept, asked: asked,
            projected: projected, jumpCount: path.jumps.count
        )
    }

    /// Jumps on the chart: made ones on the record, the rest where the pace puts them (in the window).
    static func marks(
        _ path: PathMap, window: ClosedRange<Date>, projected: [Landing], anchors: [Point], record level: (Date) -> Double
    ) -> [Milestone] {
        var milestones: [Milestone] = []
        let last = path.jumps.last?.id
        for jump in path.jumps {
            if let doneAt = jump.doneAt {
                guard doneAt >= window.lowerBound else { continue }
                milestones.append(Milestone(
                    id: jump.id, title: jump.title, date: doneAt, level: level(doneAt),
                    isDone: true, isDestination: jump.id == last
                ))
            } else if let eta = projected.first(where: { $0.id == jump.id })?.date, eta <= window.upperBound {
                milestones.append(Milestone(
                    id: jump.id, title: jump.title, date: eta, level: interpolate(anchors, at: eta),
                    isDone: false, isDestination: jump.id == last
                ))
            }
        }

        return milestones
    }

    /// Kept and asked over today and the `paceWindow` days before (today's open ones aren't missed yet).
    static func answers(_ state: LifeState, today: DayKey, calendar: Calendar) -> (kept: Int, asked: Int) {
        var kept = 0
        var asked = 0
        for offset in 0 ... paceWindow {
            let futures = TwoFutures.on(today.adding(days: -offset, calendar: calendar), in: state, calendar: calendar)
            kept += futures.forVision
            asked += futures.forVision + futures.forAntiVision + (offset == 0 ? 0 : futures.open)
        }
        return (kept, asked)
    }

    /// The record at `date`: jumps made, plus a little for every commitment kept since the last one.
    static func record(_ state: LifeState, path: PathMap, at date: Date) -> Double {
        let done = path.jumps.filter { ($0.doneAt ?? .distantFuture) <= date }
        let since = done.compactMap(\.doneAt).max() ?? .distantPast
        let keptSince = state.commitments.reduce(0) { count, commitment in
            count + commitment.history.count { $0.outcome == .done && $0.at > since && $0.at <= date }
        }
        return Double(done.count) + min(0.9, Double(keptSince) * stepPerKept)
    }

    /// Dense samples of both futures on shared dates, so the gap between them can be filled.
    static func lines(from now: Date, to end: Date, anchors: [Point], start level: Double) -> (newYou: [Point], oldYou: [Point]) {
        let samples = 48
        var newYou: [Point] = []
        var oldYou: [Point] = []
        for index in 0 ... samples {
            let date = now.addingTimeInterval(Double(index) / Double(samples) * end.timeIntervalSince(now))
            newYou.append(Point(date: date, level: interpolate(anchors, at: date)))
            let years = date.timeIntervalSince(now) / (365 * 86400)
            oldYou.append(Point(date: date, level: max(0, level - driftPerYear * years)))
        }
        return (newYou, oldYou)
    }

    /// Eases between anchors (slow out of each jump, fast into the next), flat after the last.
    static func interpolate(_ anchors: [Point], at date: Date) -> Double {
        guard let first = anchors.first else { return 0 }
        guard date > first.date else { return first.level }
        for (lhs, rhs) in zip(anchors, anchors.dropFirst()) where date <= rhs.date {
            let span = rhs.date.timeIntervalSince(lhs.date)
            let share = span > 0 ? date.timeIntervalSince(lhs.date) / span : 1
            // Half smoothstep, half straight: progress toward a jump builds, then lands.
            let eased = share * share * (3 - 2 * share) * 0.5 + share * 0.5
            return lhs.level + (rhs.level - lhs.level) * eased
        }
        return anchors.last?.level ?? first.level
    }
}
