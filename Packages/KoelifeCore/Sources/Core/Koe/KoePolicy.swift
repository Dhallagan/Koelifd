import Foundation

/// Governance: what Koe may do, when, and how often. Deterministic checks, not prompt instructions.
public struct KoePolicy: Codable, Sendable, Equatable {
    /// The kill switch. While paused Koe sends nothing on its own; check-ins you set up still come.
    public var paused: Bool
    public var quietStart: TimeOfDay
    public var quietEnd: TimeOfDay
    /// Most proactive messages a day (interrupts, nudges, reviews). Check-ins don't count.
    public var dailyBudget: Int
    /// Daily autopilot interrupts (0–3).
    public var interruptsPerDay: Int
    /// Actions Koe proposes and waits on instead of doing.
    public var askFirst: Set<KoeAction>
    /// Egress: let Claude (off the phone) write Koe's messages. Off: on-device model or fixed wording.
    public var claudeWrites: Bool

    public init(
        paused: Bool = false,
        quietStart: TimeOfDay = TimeOfDay(hour: 22),
        quietEnd: TimeOfDay = TimeOfDay(hour: 7),
        dailyBudget: Int = 4,
        interruptsPerDay: Int = 2,
        askFirst: Set<KoeAction> = [.shrinkCommitment, .dropCommitment, .startBoss],
        claudeWrites: Bool = false
    ) {
        self.paused = paused
        self.quietStart = quietStart
        self.quietEnd = quietEnd
        self.dailyBudget = dailyBudget
        self.interruptsPerDay = interruptsPerDay
        self.askFirst = askFirst
        self.claudeWrites = claudeWrites
    }

    /// Whether `date` falls in quiet hours (which may wrap past midnight).
    public func isQuiet(_ date: Date, calendar: Calendar) -> Bool {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let time = TimeOfDay(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
        if quietStart == quietEnd {
            return false
        }
        if quietStart < quietEnd {
            return time >= quietStart && time < quietEnd
        }
        return time >= quietStart || time < quietEnd
    }

    /// The budget after backing off: fewer messages when they keep going unanswered or you're on track.
    public func budget(ignoredInARow: Int, onTrack: Bool) -> Int {
        var budget = max(dailyBudget, 0)
        if ignoredInARow >= 6 {
            budget = min(budget, 1)
        } else if ignoredInARow >= 3 {
            budget = max(1, budget / 2)
        }
        if onTrack {
            budget = max(min(budget, 1), budget - 1)
        }
        return budget
    }

    public func allows(_ action: KoeAction) -> Bool {
        !paused && !askFirst.contains(action)
    }
}

/// Things Koe can do. Each is either done on its own or proposed for approval, per `KoePolicy.askFirst`.
public enum KoeAction: String, Codable, Sendable, CaseIterable {
    case message, scheduleSelf, shrinkCommitment, dropCommitment, startBoss
}

/// What may leave the phone when a remote model writes a message. Journal answers, slip reasons
/// and the thread are never sent; only these short lines are.
public enum KoeEgress {
    public enum Field: String, CaseIterable, Sendable { case identity, stakes, win, mission, boss, rules, draft }

    public static let toClaude: Set<Field> = [.identity, .stakes, .win, .mission, .boss, .draft]
    public static let onDevice: Set<Field> = Set(Field.allCases)
}
