import Foundation

/// What started a run.
public enum KoeTrigger: String, Codable, Sendable {
    /// The app came to the foreground.
    case opened
    /// The person tapped a notification.
    case notificationTapped
    /// The person typed, talked or answered a card.
    case personActed
    /// The 30-second tick while the app is open.
    case tick
    /// iOS woke the app in the background (the heartbeat).
    case heartbeat

    /// Whether the person was there (counts as activity and as engagement with recent messages).
    public var isInteractive: Bool {
        switch self {
        case .opened, .notificationTapped, .personActed: true
        case .tick, .heartbeat: false
        }
    }

    /// Interactive runs jump ahead of background ones in the inbox.
    var priority: Int {
        isInteractive ? 0 : 1
    }
}

/// A run request, saved before it's processed so nothing is lost if the run is cut off.
public struct KoeEvent: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var trigger: KoeTrigger
    public var at: Date

    public init(id: UUID = UUID(), trigger: KoeTrigger, at: Date) {
        self.id = id
        self.trigger = trigger
        self.at = at
    }
}

/// The record of one run: what triggered it, what Koe noticed, what it sent, and (later) whether
/// the person engaged. Dreaming learns from these; the activity screen shows them.
public struct RunTrace: Codable, Sendable, Equatable, Identifiable {
    public enum Outcome: String, Codable, Sendable { case engaged, ignored }

    public var id: UUID
    public var at: Date
    public var trigger: KoeTrigger
    public var steps: [String]
    /// Proactive messages sent in this run (thread message ids).
    public var sent: [UUID]
    /// What the message was for ("interrupt", "silence", "hiddenGoal" …), for learning.
    public var kinds: [String]
    /// When the first proactive message reached the person (its scheduled time).
    public var sentAt: Date?
    public var outcome: Outcome?

    public init(id: UUID = UUID(), at: Date, trigger: KoeTrigger, steps: [String] = []) {
        self.id = id
        self.at = at
        self.trigger = trigger
        self.steps = steps
        sent = []
        kinds = []
        sentAt = nil
        outcome = nil
    }
}

public enum KoeTraces {
    /// How long a proactive message has to get a response before it counts as ignored.
    public static let engagementWindow: TimeInterval = 6 * 3600
    public static let keep = 300

    /// Attaches delayed outcomes: engaged if the person showed up within the window, else ignored.
    static func attachOutcomes(_ agent: inout KoeAgentState, now: Date) {
        for index in agent.traces.indices where agent.traces[index].outcome == nil {
            guard let sentAt = agent.traces[index].sentAt else { continue }
            if let activity = agent.lastUserActivity, activity >= sentAt, activity <= sentAt + engagementWindow {
                agent.traces[index].outcome = .engaged
            } else if now > sentAt + engagementWindow {
                agent.traces[index].outcome = .ignored
            }
        }
    }

    /// Proactive messages in a row (newest first) that went unanswered.
    public static func ignoredInARow(_ agent: KoeAgentState) -> Int {
        var count = 0
        for trace in agent.traces.reversed() where trace.sentAt != nil {
            guard let outcome = trace.outcome else { continue }
            if outcome == .ignored {
                count += 1
            } else {
                break
            }
        }
        return count
    }
}
