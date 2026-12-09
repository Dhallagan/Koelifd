import Foundation

/// One thing Koe knows. Memory is plain text with a key, like files in a folder: the hard part is
/// curation (newest wins on the same key, stale entries are pruned by dreaming), not storage.
public struct MemoryEntry: Codable, Sendable, Equatable, Identifiable {
    /// User-scoped: about this person. Agent-scoped: what Koe has learned about its own work
    /// (which messages get answered, what it changed). Method knowledge is the read-only third scope,
    /// `KoeMethod.principles`, shipped with the app.
    public enum Scope: String, Codable, Sendable { case user, agent }

    /// Where it came from: seeded from the reset and import, a correction by the person, an outcome
    /// Koe measured, or something discovered while working.
    public enum Source: String, Codable, Sendable { case seed, feedback, outcome, discovery }

    public var id: UUID
    public var scope: Scope
    public var source: Source
    /// Stable topic, e.g. "seed.identity" or "pattern.slip". One entry per key.
    public var key: String
    public var text: String
    public var createdAt: Date
    /// Last time it was written or confirmed; dreaming prunes old unconfirmed entries.
    public var confirmedAt: Date

    public init(id: UUID = UUID(), scope: Scope, source: Source, key: String, text: String, at: Date) {
        self.id = id
        self.scope = scope
        self.source = source
        self.key = key
        self.text = text
        createdAt = at
        confirmedAt = at
    }

    /// A correction from the person is never overwritten by something Koe inferred.
    public var isPinned: Bool {
        source == .feedback
    }
}

/// Organization-scoped knowledge: the method from the article. Read-only; ships with the app.
public enum KoeMethod {
    public static let principles: [String] = [
        "Judge by movement, not words. When actions and words split, name the goal the behavior is serving.",
        "Procrastination protects a hidden goal, often avoiding judgment. Ask what is being protected, not why they're lazy.",
        "Push the person, not the task: point at who they're becoming and what's at stake. Never guilt.",
        "Interrupts break autopilot only if they keep coming at unexpected times.",
        "The month project is the boss fight. Daily quests should move it; cut what doesn't.",
        "Constraints are the rules of the game. Name the rule when it's at risk.",
        "Match the challenge to the skill: when it's easy, make it harder; when it keeps slipping, make it smaller.",
        "Dissonance is the signal to reset. When drift lasts, suggest redoing the 1-day reset.",
    ]
}

public extension KoeAgentState {
    /// Writes `text` under `key`. The same key is replaced (newest wins), except that an inferred
    /// entry never overwrites a correction the person made.
    mutating func remember(_ text: String, key: String, scope: MemoryEntry.Scope, source: MemoryEntry.Source, at now: Date) {
        let text = text.trimmed
        guard !text.isEmpty else { return }
        // What the person removed stays removed; only they can bring it back.
        if source == .feedback {
            forgottenKeys.remove(key)
        } else if forgottenKeys.contains(key) {
            return
        }
        if let index = memory.firstIndex(where: { $0.key == key }) {
            if memory[index].isPinned, source != .feedback {
                return
            }
            memory[index].text = text
            memory[index].source = source
            memory[index].scope = scope
            memory[index].confirmedAt = now
        } else {
            memory.append(MemoryEntry(scope: scope, source: source, key: key, text: text, at: now))
        }
    }

    /// The person's correction: replaces the text and pins it.
    mutating func correct(_ id: UUID, text: String, at now: Date) {
        guard let index = memory.firstIndex(where: { $0.id == id }) else { return }
        let text = text.trimmed
        guard !text.isEmpty else { return forget(id) }
        memory[index].text = text
        memory[index].source = .feedback
        memory[index].confirmedAt = now
    }

    mutating func forget(_ id: UUID) {
        guard let entry = memory.first(where: { $0.id == id }) else { return }
        memory.removeAll { $0.id == id }
        // Whatever the person removes stays removed: re-seeding skips these keys, including a
        // seed they corrected first (a correction turns its source into feedback).
        forgottenKeys.insert(entry.key)
    }

    /// Most recently confirmed first.
    func recall(_ scope: MemoryEntry.Scope? = nil, limit: Int = 50) -> [MemoryEntry] {
        Array(memory.filter { scope == nil || $0.scope == scope }.sorted { $0.confirmedAt > $1.confirmedAt }.prefix(limit))
    }

    /// Entries that share a word with `text`, for progressive disclosure: only what's relevant
    /// goes into a prompt. Falls back to the newest user entries.
    func relevant(to text: String, limit: Int = 5) -> [MemoryEntry] {
        let words = GameRules.keywords(text)
        let matching = memory.filter { !GameRules.keywords($0.text).isDisjoint(with: words) }
        let pool = matching.isEmpty ? recall(.user) : matching.sorted { $0.confirmedAt > $1.confirmedAt }
        return Array(pool.prefix(limit))
    }
}

public enum KoeSeeding {
    /// Seeds user memory from the reset's direction and the AI import. Idempotent; never
    /// overwrites corrections, and skips what the person forgot.
    public static func seed(_ agent: inout KoeAgentState, from state: LifeState, at now: Date) {
        var lines: [(String, String)] = [
            ("seed.identity", state.direction.identity),
            ("seed.vision", ResetSession.headline(state.direction.vision, maxLength: 200)),
            ("seed.antiVision", ResetSession.headline(state.direction.antiVision, maxLength: 200)),
            ("seed.yearGoal", state.direction.yearGoal),
            ("seed.monthFocus", state.direction.currentFocus),
        ]
        if let about = state.aboutYou {
            for (index, section) in about.sections.prefix(6).enumerated() {
                lines.append(("seed.import.\(index)", "\(section.heading.label): \(ResetSession.headline(section.text, maxLength: 200))"))
            }
        }
        // Import details go when the import is forgotten or replaced by a shorter one; the
        // person's own corrections (feedback) stay.
        let imported = Set(lines.map(\.0).filter { $0.hasPrefix("seed.import.") })
        agent.memory.removeAll { $0.source == .seed && $0.key.hasPrefix("seed.import.") && !imported.contains($0.key) }
        for (key, text) in lines where !text.isBlank && !agent.forgottenKeys.contains(key) {
            guard agent.memory.first(where: { $0.key == key })?.text != text.trimmed else { continue }
            agent.remember(text, key: key, scope: .user, source: .seed, at: now)
        }
    }
}
