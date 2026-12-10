import Foundation

/// How Koe words what it says on its own, in the person's own words where it has them.
/// Fixed wording that always works; a language model may reword it (see `KoeContext`).
public enum KoeVoice {
    /// The article's interrupt questions, all nine.
    public static let interruptPrompts: [Prompt] = Prompts.interrupts + [
        Prompt(id: "in6", section: .interrupt, text: "What did I do today out of identity protection rather than real desire?"),
        Prompt(id: "in7", section: .interrupt, text: "When did I feel most alive today? When did I feel most dead?"),
        Prompt(id: "in8", section: .interrupt, text: "Where in my life am I trading aliveness for safety?"),
        Prompt(
            id: "in9",
            section: .interrupt,
            text: "What's the smallest version of the person I want to become that I could be tomorrow?"
        ),
    ]

    /// An interrupt, filled with the person's own lines where the question allows it.
    public static func interrupt(_ prompt: Prompt, game: Game, direction: Direction) -> String {
        switch prompt.id {
        case "in3" where !game.stakes.isBlank && !game.win.isBlank:
            "Am I moving toward \(quote(game.stakes)) or \(quote(game.win))?"
        // Only a short identity fits in the question; a long one would be a paragraph.
        case "in5" where !direction.identity.isBlank && words(direction.identity) <= 8:
            "\(direction.identity.trimmed) What would that person do in the next hour?"
        default:
            prompt.text
        }
    }

    public static func silence(_ game: Game, direction: Direction) -> String {
        if !game.stakes.isBlank {
            return "Two quiet days. Still true: \(quote(game.stakes))?"
        }
        if !direction.identity.isBlank {
            return "Two quiet days. One thing for today?"
        }
        return "Two quiet days. One thing for today?"
    }

    public static func hiddenGoal(_ commitment: Commitment) -> String {
        "\(quote(commitment.shortTitle)) slipped twice. What would you risk by doing it?"
    }

    public static func offBoss(_ boss: BossFight) -> String {
        "Nothing today moves \(quote(boss.title)). Swap one in?"
    }

    public static func strongWeek(done: Int) -> String {
        "\(done) for \(done) this week. Ready for a harder quest?"
    }

    public static func longDrift(_ game: Game) -> String {
        let toward = game.stakes.isBlank ? "" : " toward \(quote(game.stakes))"
        return "Two weeks of drift\(toward). Redo the reset this weekend?"
    }

    public static func shrink(_ commitment: Commitment, misses: Int) -> String {
        "\(quote(commitment.shortTitle)) slipped \(misses) days. Shrink it, drop it, or keep it?"
    }

    public static func weeklyReview(_ boss: BossFight, in state: LifeState, today: DayKey, calendar: Calendar) -> String {
        let left = GameRules.daysLeft(boss, today: today, calendar: calendar)
        let hits = GameRules.hits(boss, in: state)
        let quests = hits == 1 ? "1 quest done" : "\(hits) quests done"
        return "\(quote(boss.title)): \(left) days left, \(quests). One change this week?"
    }

    public static func bossOver(_ boss: BossFight, in _: LifeState) -> String {
        "Boss fight over: \(quote(boss.title)). Did you win?"
    }

    public static func ruleCheck(_ rule: Rule) -> String {
        "Your rule: \(quote(rule.text)). Did it hold today?"
    }

    /// The reason the person gave for a slip, brought back the next morning.
    public static func followUp(on commitment: Commitment, reason: String) -> String {
        let ask = "Do \(quote(commitment.shortTitle)) first today?"
        return reason.count > 40 ? ask : "\(quote(reason)) got in the way. \(ask)"
    }

    // MARK: Lock-screen copy

    /// The morning notification: today's quests, tied to the boss fight when they serve it.
    public static func morningBody(open: [Agenda.Item], game: Game) -> String {
        guard let first = open.first else { return "Nothing on today. One thing?" }
        let start = quote(first.commitment.shortTitle)
        let text = open.count == 1 ? "One quest today: \(start)." : "\(open.count) quests today. Start with \(start)."
        if let boss = game.boss, open.contains(where: { GameRules.serves($0.commitment, boss) }) {
            return fitted(text, " Feeds \(quote(boss.title)).")
        }
        return text
    }

    /// The evening notification: vision against stakes.
    public static func eveningBody(game: Game) -> String {
        guard !game.win.isBlank, !game.stakes.isBlank else { return "Which life did today vote for? Take a look." }
        return "Did today vote for \(quote(game.win)) or \(quote(game.stakes))?"
    }

    /// A check-in notification. After two slips it carries the stakes, so the lock screen pushes too.
    public static func checkInBody(_ item: Agenda.Item, game: Game) -> String {
        let question = CheckInVoice.question(for: item)
        guard item.missedInARow >= 2, !game.stakes.isBlank else { return question }
        return fitted(question, " You refuse \(quote(game.stakes)).")
    }

    static func quote(_ text: String) -> String {
        // Quotes stay short: up to five words as written, else a name of at most four words.
        let line = ResetSession.headline(text.trimmed, maxLength: 200)
        let name = words(line) <= 5 ? line : ShortName.make(line)
        let trimmed = name.last.map { ".!".contains($0) } == true ? String(name.dropLast()) : name
        return "\"\(trimmed)\""
    }

    /// Koe's wordiness budget for one message (docs/design/screenshot-evals.md).
    public static let maxWords = 16

    static func words(_ text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count { $0.contains { $0.isLetter || $0.isNumber } }
    }

    /// `text` plus `extra` when the two still fit the budget, else `text` alone.
    static func fitted(_ text: String, _ extra: String) -> String {
        words(text + extra) <= maxWords ? text + extra : text
    }
}
