import Foundation

/// A time of day, in the user's calendar.
public struct TimeOfDay: Codable, Sendable, Hashable, Comparable, CustomStringConvertible {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int = 0) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    public static let morning = Self(hour: 9)
    public static let evening = Self(hour: 18)

    public func on(_ day: DayKey, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day.date(calendar: calendar))
            ?? day.date(calendar: calendar)
    }

    public var description: String {
        let displayHour = hour % 12 == 0 ? 12 : hour % 12
        let m = minute < 10 ? "0\(minute)" : "\(minute)"
        return "\(displayHour):\(m) \(hour < 12 ? "AM" : "PM")"
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.hour, lhs.minute) < (rhs.hour, rhs.minute)
    }
}

/// How often a commitment comes due.
public enum Schedule: Codable, Sendable, Hashable {
    /// Once. `due` nil means "someday": it shows up until it's done, checked in on daily.
    case once(due: DayKey?)
    /// Every day.
    case daily
    /// Monday–Friday.
    case weekdays
    /// On specific weekdays (1 = Sunday … 7 = Saturday, like `Calendar`).
    case weekly(Set<Int>)
    /// On one day of the month (1–31); a short month asks on its last day instead.
    case monthly(day: Int)

    private static func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEEMMMd")
        return formatter.string(from: date)
    }

    public var isRecurring: Bool {
        if case .once = self {
            return false
        }
        return true
    }

    /// Whether this schedule asks for the commitment on `day`.
    public func isDue(on day: DayKey, calendar: Calendar = .current) -> Bool {
        switch self {
        case let .once(due):
            guard let due else { return true }
            return day >= due
        case .daily:
            return true
        case .weekdays:
            let weekday = calendar.component(.weekday, from: day.date(calendar: calendar))
            return (2 ... 6).contains(weekday)
        case let .weekly(days):
            return days.contains(calendar.component(.weekday, from: day.date(calendar: calendar)))
        case let .monthly(dayOfMonth):
            let date = day.date(calendar: calendar)
            let length = calendar.range(of: .day, in: .month, for: date)?.count ?? 31
            return calendar.component(.day, from: date) == min(max(dayOfMonth, 1), length)
        }
    }

    public var label: String {
        switch self {
        case let .once(due): due.map { "By " + Self.shortDate($0.date()) } ?? "Until it's done"
        case .daily: "Every day"
        case .weekdays: "Weekdays"
        case let .weekly(days):
            "Every " + days.sorted().map { Calendar.current.shortWeekdaySymbols[($0 - 1) % 7] }.joined(separator: ", ")
        case let .monthly(day): "Monthly on the " + Self.ordinal(day)
        }
    }

    private static func ordinal(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: number)) ?? "\(number)"
    }

    /// Whether the first ask falls on the day the commitment was made: a habit or undated to-do added
    /// after its check-in time ("every day at 7am", added at 6:30 PM) starts tomorrow, not with a late "did you?".
    public func startsOnCreationDay(_ commitment: Commitment, calendar: Calendar = .current) -> Bool {
        // A dated one-off is asked about on its day; a recurring habit or an undated to-do waits a day.
        if case .once(due: _?) = self {
            return true
        }
        let day = DayKey(commitment.createdAt, calendar: calendar)
        return commitment.checkInTime.on(day, calendar: calendar) >= commitment.createdAt
    }
}

public enum CommitmentStatus: String, Codable, Sendable {
    case active, done, dropped
}

/// What happened when the user was asked about a commitment on a day.
public enum Outcome: String, Codable, Sendable {
    /// Did it.
    case done
    /// Not today; ask again tomorrow.
    case notToday
    /// Not doing it anymore.
    case dropped
}

public struct CheckIn: Codable, Sendable, Equatable {
    public var day: DayKey
    public var outcome: Outcome
    /// Optional "what's in the way?" answer when it wasn't done.
    public var note: String
    public var at: Date

    public init(day: DayKey, outcome: Outcome, note: String = "", at: Date) {
        self.day = day
        self.outcome = outcome
        self.note = note
        self.at = at
    }
}

/// Something the user said they'd do. The agent follows up on it.
public extension Commitment {
    /// The title cut to a few words for messages and rows (at most eight words, about 40 characters);
    /// a pasted paragraph still reads as a to-do. Rows also clamp it to one line.
    var shortTitle: String {
        ShortName.todo(title)
    }

    /// The title for a one-line row on the smallest iPhone: at most six words and about 32 characters,
    /// cut at a whole word ("Send five personalised outreach…"), never mid-word by the layout.
    var rowTitle: String {
        ShortName.todo(title, words: 6, limit: 32)
    }
}

public struct Commitment: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var notes: String
    public var schedule: Schedule
    /// When to check in on the day it's due.
    public var checkInTime: TimeOfDay
    public var status: CommitmentStatus
    public var createdAt: Date
    /// Most recent last.
    public var history: [CheckIn]
    /// When it stopped being followed without an answer that day (a path step withdrawn), so past
    /// days still count it as open. Optional so older saved data decodes unchanged.
    public var endedAt: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        schedule: Schedule = .once(due: nil),
        checkInTime: TimeOfDay = .evening,
        status: CommitmentStatus = .active,
        createdAt: Date,
        history: [CheckIn] = []
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.schedule = schedule
        self.checkInTime = checkInTime
        self.status = status
        self.createdAt = createdAt
        self.history = history
    }

    public func checkIn(on day: DayKey) -> CheckIn? {
        history.last { $0.day == day }
    }
}

/// Dan Koe-style direction the agent uses for context and prioritising. All optional.
public struct Direction: Codable, Sendable, Equatable {
    /// "I am …" statement from the reset.
    public var identity: String
    /// The life you're building toward.
    public var vision: String
    /// The life you refuse to drift into.
    public var antiVision: String
    /// The one goal for this year.
    public var yearGoal: String
    /// The project that matters most this month.
    public var currentFocus: String

    public init(identity: String = "", vision: String = "", antiVision: String = "", yearGoal: String = "", currentFocus: String = "") {
        self.identity = identity
        self.vision = vision
        self.antiVision = antiVision
        self.yearGoal = yearGoal
        self.currentFocus = currentFocus
    }

    /// These fields, with any non-blank field from `other` written over them.
    public func filled(from other: Self) -> Self {
        func pick(_ new: String, _ old: String) -> String {
            new.isBlank ? old : new.trimmed
        }
        return Self(
            identity: pick(other.identity, identity),
            vision: pick(other.vision, vision),
            antiVision: pick(other.antiVision, antiVision),
            yearGoal: pick(other.yearGoal, yearGoal),
            currentFocus: pick(other.currentFocus, currentFocus)
        )
    }

    public var isEmpty: Bool {
        identity.isBlank && vision.isBlank && antiVision.isBlank && yearGoal.isBlank && currentFocus.isBlank
    }
}

public struct Settings: Codable, Sendable, Equatable {
    public var aiHelpEnabled: Bool
    public var morningBriefing: TimeOfDay
    public var eveningReview: TimeOfDay
    public var onboardingDone: Bool

    public init(
        aiHelpEnabled: Bool = true,
        morningBriefing: TimeOfDay = TimeOfDay(hour: 8),
        eveningReview: TimeOfDay = TimeOfDay(hour: 20, minute: 30),
        onboardingDone: Bool = false
    ) {
        self.aiHelpEnabled = aiHelpEnabled
        self.morningBriefing = morningBriefing
        self.eveningReview = eveningReview
        self.onboardingDone = onboardingDone
    }
}

/// The whole persisted state. Small enough to load and save as one document.
public struct LifeState: Codable, Sendable, Equatable {
    public static let currentVersion = 1

    public var version: Int
    public var commitments: [Commitment]
    public var direction: Direction
    public var settings: Settings
    /// The reset in progress, or the last finished one.
    public var reset: ResetSession?
    /// The coach conversation, oldest first.
    public var thread: [ThreadMessage]
    public var coach: CoachMemory
    /// The jumps from where you are to who you want to be. Nil until mapped.
    public var path: PathMap?
    /// What the person's own AI assistant knows about them, pasted in (spec 0004). Nil until imported.
    /// Optional so older saved data decodes unchanged.
    public var aboutYou: AboutYou?
    /// The persistent agent (game, memory, schedules, traces, policy). Read it through `koe`.
    /// Optional so older saved data decodes unchanged.
    public var agentState: KoeAgentState?

    public init(
        version: Int = Self.currentVersion,
        commitments: [Commitment] = [],
        direction: Direction = Direction(),
        settings: Settings = Settings(),
        reset: ResetSession? = nil,
        thread: [ThreadMessage] = [],
        coach: CoachMemory = CoachMemory(),
        path: PathMap? = nil,
        aboutYou: AboutYou? = nil,
        agentState: KoeAgentState? = nil
    ) {
        self.version = version
        self.commitments = commitments
        self.direction = direction
        self.settings = settings
        self.reset = reset
        self.thread = thread
        self.coach = coach
        self.path = path
        self.aboutYou = aboutYou
        self.agentState = agentState
    }

    public var active: [Commitment] {
        commitments.filter { $0.status == .active }
    }

    /// True once the user has finished a reset (or skipped it) and the coach is running.
    public var hasStarted: Bool {
        settings.onboardingDone
    }

    /// Before onboarding, the reset screens to show: nil means the front door (welcome and jump).
    /// A reset that was set aside waits behind the jump; the coach continues it later.
    public var resetPhaseBeforeOnboarding: ResetPhase? {
        guard let reset, reset.isUnderWay, reset.setAsideAt == nil else { return nil }
        return reset.phase
    }

    public func commitment(_ id: UUID) -> Commitment? {
        commitments.first { $0.id == id }
    }

    public mutating func update(_ id: UUID, _ change: (inout Commitment) -> Void) {
        guard let index = commitments.firstIndex(where: { $0.id == id }) else { return }
        change(&commitments[index])
    }
}

extension String {
    var isBlank: Bool {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
