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
        case "in5" where !direction.identity.isBlank:
            "\(direction.identity.trimmed) What would that person do in the next hour?"
        default:
            prompt.text
        }
    }

    public static func silence(_ game: Game, direction: Direction) -> String {
        if !game.stakes.isBlank {
            return "Two quiet days. You wrote: \(quote(game.stakes)). Still true? One word is enough."
        }
        if !direction.identity.isBlank {
            return "Two quiet days. You said: \(quote(direction.identity)). What's one thing that person does today?"
        }
        return "Two quiet days. What's one thing you'll do today? Tell me and I'll hold you to it."
    }

    public static func hiddenGoal(_ commitment: Commitment) -> String {
        "\(quote(commitment.shortTitle)) slipped twice. Someone watching might say it's protecting you from being judged. "
            + "What would you risk if you actually did it?"
    }

    public static func offBoss(_ boss: BossFight) -> String {
        "None of today's quests moves the boss fight: \(quote(boss.title)). Swap one, or add the smallest step that does?"
    }

    public static func strongWeek(done: Int) -> String {
        "\(done) for \(done) this week. That's too easy for who you're becoming. Ready for a harder quest?"
    }

    public static func longDrift(_ game: Game) -> String {
        let stakes = game.stakes.isBlank ? "" : " You wrote that you refuse this: \(quote(game.stakes))."
        return "Two weeks of drift.\(stakes) That's the signal to reset, not to try harder. Redo the 1-day reset this weekend?"
    }

    public static func shrink(_ commitment: Commitment, misses: Int) -> String {
        "\(quote(commitment.shortTitle)) has slipped \(misses) days running. Shrink it so you still get a vote, drop it, or keep it as it is?"
    }

    public static func weeklyReview(_ boss: BossFight, in state: LifeState, today: DayKey, calendar: Calendar) -> String {
        let left = GameRules.daysLeft(boss, today: today, calendar: calendar)
        let hits = GameRules.hits(boss, in: state)
        let quests = hits == 1 ? "1 quest done" : "\(hits) quests done"
        return "Boss fight check: \(quote(boss.title)). \(left) days left, \(quests). What's one change for this week?"
    }

    public static func bossOver(_ boss: BossFight, in state: LifeState) -> String {
        let mission = state.koe.game.mission.isBlank ? "" : " Did it keep \(quote(state.koe.game.mission)) possible?"
        return "Boss fight over: \(quote(boss.title)).\(mission) Did you win?"
    }

    public static func ruleCheck(_ rule: Rule) -> String {
        "Your rule: \(quote(rule.text)). Did it hold today?"
    }

    /// The reason the person gave for a slip, brought back the next morning.
    public static func followUp(on commitment: Commitment, reason: String) -> String {
        let reason = reason.count > 60 ? "that" : quote(reason.lowercasedFirst)
        return "Yesterday \(reason) got in the way of \(quote(commitment.shortTitle)). Do it first today, before it gets a chance?"
    }

    // MARK: Lock-screen copy

    /// The morning notification: today's quests, tied to the boss fight when they serve it.
    public static func morningBody(open: [Agenda.Item], game: Game) -> String {
        guard !open.isEmpty else { return "Nothing on today yet. What's one thing the person you're becoming would do?" }
        let titles = open.prefix(3).map(\.commitment.title.trimmed)
        var text = "Today's quests: " + titles.joined(separator: ", ") + "."
        if let boss = game.boss, open.contains(where: { GameRules.serves($0.commitment, boss) }) {
            text += " Feeds the boss fight: \(boss.title)."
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
        return "\(question) You refuse \(quote(game.stakes))."
    }

    static func quote(_ text: String) -> String {
        let text = text.trimmed
        let trimmed = text.last.map { ".!".contains($0) } == true ? String(text.dropLast()) : text
        return "\"\(trimmed)\""
    }
}
