import Foundation

/// Everything the persistent agent keeps between runs. Saved inside `LifeState`, so it is durable:
/// a run that's cut off (the app killed, a background task expiring) resumes from the inbox.
public struct KoeAgentState: Codable, Sendable, Equatable {
    public var game: Game
    public var memory: [MemoryEntry]
    /// Seed keys the person removed; seeding won't bring them back.
    public var forgottenKeys: Set<String>
    /// Runs Koe scheduled for itself (the self-scheduling tool).
    public var schedules: [AgentSchedule]
    /// Keys of schedules already delivered into the thread, so a replayed run never repeats one.
    public var delivered: Set<String>
    /// Events waiting to run, oldest first. Removed only after their trace is written.
    public var inbox: [KoeEvent]
    /// What each run saw and did, newest last.
    public var traces: [RunTrace]
    /// Proposals waiting for the person (human in the loop).
    public var approvals: [Approval]
    public var policy: KoePolicy
    /// The heartbeat's checklist. Dreaming can switch items off and back on.
    public var heartbeat: [HeartbeatItem]
    /// Signal keys already acted on ("hidden|<id>|<day>"), so each fires once.
    public var signalsSent: Set<String>
    /// Proactive messages sent on `sentDay` (for the daily budget).
    public var sentToday: Int
    public var sentDay: DayKey?
    public var lastUserActivity: Date?
    public var lastDream: DayKey?
    /// Hours (0–23) when the person answers fastest, learned by dreaming. Interrupts lean toward them.
    public var preferredHours: [Int]
    /// Dreaming lowers this when interrupts keep going unanswered (0, -1, -2).
    public var interruptAdjustment: Int
    /// Set after "Make it smaller": the next thing the person says becomes the new, smaller title.
    public var awaitingShrinkFor: UUID?
    /// Set after a boss fight ends: the next thing the person says becomes the next fight.
    public var awaitingNextBoss: Bool
    /// Reworded text for upcoming schedules (by schedule key), written by the language model.
    public var rewrites: [String: String]
    /// Rewrites Claude wrote from the egress-safe fields only. On-device rewrites may draw on
    /// memory, so only these may reach Koe's server.
    public var cloudSafeRewrites: Set<String>
    /// The fixed draft each rewrite was written from. A rewrite is used only while its draft is
    /// unchanged, so a progress count or a boss title never goes stale.
    public var rewriteSources: [String: String]
    /// The last snapshot Koe's server accepted. Saved, so a cold launch still knows which alerts
    /// the server holds (and keeps the ones that just came due).
    public var cloudSnapshot: KoeCloudSnapshot?

    public init() {
        game = Game()
        memory = []
        forgottenKeys = []
        schedules = []
        delivered = []
        inbox = []
        traces = []
        approvals = []
        policy = KoePolicy()
        heartbeat = HeartbeatItem.defaults
        signalsSent = []
        sentToday = 0
        sentDay = nil
        lastUserActivity = nil
        lastDream = nil
        preferredHours = []
        interruptAdjustment = 0
        awaitingShrinkFor = nil
        awaitingNextBoss = false
        rewrites = [:]
        cloudSafeRewrites = []
        rewriteSources = [:]
        cloudSnapshot = nil
    }

    public func isEnabled(_ check: HeartbeatItem.Check) -> Bool {
        heartbeat.first { $0.check == check }?.enabled ?? true
    }

    /// Proactive messages already sent on `day`.
    public func sent(on day: DayKey) -> Int {
        sentDay == day ? sentToday : 0
    }

    mutating func countSend(on day: DayKey) {
        if sentDay != day {
            sentDay = day
            sentToday = 0
        }
        sentToday += 1
    }
}

public extension LifeState {
    /// The persistent agent's state. Older saved data has none and starts fresh.
    var koe: KoeAgentState {
        get { agentState ?? KoeAgentState() }
        set { agentState = newValue }
    }
}

/// One line of the heartbeat checklist: something Koe checks on every run.
public struct HeartbeatItem: Codable, Sendable, Equatable, Identifiable {
    public enum Check: String, Codable, Sendable, CaseIterable {
        case hiddenGoal, shrink, silence, offBoss, strongWeek, longDrift, bossReview, bossOver, rules, interrupts
    }

    public var id: String {
        check.rawValue
    }

    public var check: Check
    public var enabled: Bool
    /// Why it's on or off, when dreaming changed it.
    public var note: String

    public init(check: Check, enabled: Bool = true, note: String = "") {
        self.check = check
        self.enabled = enabled
        self.note = note
    }

    public static var defaults: [Self] {
        Check.allCases.map { Self(check: $0) }
    }

    public var label: String {
        switch check {
        case .hiddenGoal: "Ask what you're protecting when something slips twice"
        case .shrink: "Offer to shrink what slips three times"
        case .silence: "Check in after 2 quiet days"
        case .offBoss: "Flag days where nothing moves the boss fight"
        case .strongWeek: "Raise the bar after a strong week"
        case .longDrift: "Suggest a new reset after long drift"
        case .bossReview: "Sunday boss-fight review"
        case .bossOver: "Close the boss fight at month end"
        case .rules: "Ask whether your rules held"
        case .interrupts: "Daily autopilot interrupts"
        }
    }
}

/// A proposal Koe makes that changes your plan, so it waits for your yes.
public struct Approval: Codable, Sendable, Equatable, Identifiable {
    public enum Kind: Codable, Sendable, Equatable {
        /// Slipped 3+ times: make it smaller, drop it, or keep it.
        case shrink(commitmentID: UUID)
        /// The boss fight's end date passed: won or lost.
        case bossOver(bossID: UUID)
        /// Long drift: redo the 1-day reset?
        case redoReset
    }

    public var id: UUID
    public var kind: Kind
    public var createdAt: Date
    /// Index into `options` once answered.
    public var answer: Int?

    public init(id: UUID = UUID(), kind: Kind, createdAt: Date, answer: Int? = nil) {
        self.id = id
        self.kind = kind
        self.createdAt = createdAt
        self.answer = answer
    }

    public var options: [String] {
        switch kind {
        case .shrink: ["Make it smaller", "Drop it", "Keep it"]
        case .bossOver: ["Won", "Lost"]
        case .redoReset: ["Redo the reset", "Not now"]
        }
    }
}
