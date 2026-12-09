import Foundation

/// The game the person set up, in the article's terms: the anti-vision is the stakes, the vision is
/// how you win, the year goal is the mission, the month project is the boss fight, daily commitments
/// are the quests and constraints are the rules. Structure and language only: no points, no XP.
public struct Game: Codable, Sendable, Equatable {
    /// The anti-vision in one sentence: the line Koe quotes when you drift.
    public var stakes: String
    /// The vision in one sentence.
    public var win: String
    /// The one goal for the year.
    public var mission: String
    /// This month's project, with an end date. Nil until there's a month focus.
    public var boss: BossFight?
    /// What you won't sacrifice to get there.
    public var rules: [Rule]
    /// Boss fights already over, newest last.
    public var pastBosses: [BossFight]

    public init(
        stakes: String = "", win: String = "", mission: String = "", boss: BossFight? = nil, rules: [Rule] = [],
        pastBosses: [BossFight] = []
    ) {
        self.stakes = stakes
        self.win = win
        self.mission = mission
        self.boss = boss
        self.rules = rules
        self.pastBosses = pastBosses
    }
}

public struct BossFight: Codable, Sendable, Equatable, Identifiable {
    public enum Result: String, Codable, Sendable { case won, lost }

    public var id: UUID
    public var title: String
    public var startsOn: DayKey
    public var endsOn: DayKey
    /// Commitments explicitly linked to this fight (quests). Others can still match by wording.
    public var quests: Set<UUID>
    public var result: Result?

    public init(id: UUID = UUID(), title: String, startsOn: DayKey, endsOn: DayKey, quests: Set<UUID> = [], result: Result? = nil) {
        self.id = id
        self.title = title
        self.startsOn = startsOn
        self.endsOn = endsOn
        self.quests = quests
        self.result = result
    }
}

/// A constraint. With `checkAt`, Koe asks once a day at that time whether it held.
public struct Rule: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var text: String
    public var checkAt: TimeOfDay?

    public init(id: UUID = UUID(), text: String, checkAt: TimeOfDay? = nil) {
        self.id = id
        self.text = text
        self.checkAt = checkAt
    }
}

/// Pure rules for the game's shape.
public enum GameRules {
    /// Fills blank parts of the game from the reset's direction. Never overwrites what the person wrote.
    public static func seed(_ game: inout Game, from direction: Direction, today: DayKey, calendar: Calendar) {
        if game.stakes.isBlank {
            game.stakes = ResetSession.headline(direction.antiVision, maxLength: 120)
        }
        if game.win.isBlank {
            game.win = ResetSession.headline(direction.vision, maxLength: 120)
        }
        if game.mission.isBlank {
            game.mission = direction.yearGoal.trimmed
        }
        // Only the very first fight comes from the reset; after that the person names each one.
        if game.boss == nil, game.pastBosses.isEmpty, !direction.currentFocus.isBlank {
            game.boss = BossFight(
                title: ResetSession.headline(direction.currentFocus, maxLength: 90), startsOn: today,
                endsOn: defaultEnd(from: today, calendar: calendar)
            )
        }
    }

    /// After a repeat reset: the stakes, win and mission follow the new answers, and a new month
    /// focus becomes the boss fight (the old one is filed, unfinished).
    public static func reconcile(_ game: inout Game, with direction: Direction, today: DayKey, calendar: Calendar) {
        let stakes = ResetSession.headline(direction.antiVision, maxLength: 120)
        let win = ResetSession.headline(direction.vision, maxLength: 120)
        if !stakes.isBlank {
            game.stakes = stakes
        }
        if !win.isBlank {
            game.win = win
        }
        if !direction.yearGoal.isBlank {
            game.mission = direction.yearGoal.trimmed
        }
        let focus = ResetSession.headline(direction.currentFocus, maxLength: 90)
        if !focus.isBlank, game.boss?.title != focus {
            start(&game, title: focus, today: today, calendar: calendar)
        }
    }

    /// The last day of this month, or of next month when fewer than 10 days are left.
    public static func defaultEnd(from today: DayKey, calendar: Calendar) -> DayKey {
        let date = today.date(calendar: calendar)
        let length = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        let endOfMonth = DayKey(year: today.year, month: today.month, day: length)
        guard length - today.day < 10 else { return endOfMonth }
        let nextMonth = endOfMonth.adding(days: 1, calendar: calendar)
        let nextLength = calendar.range(of: .day, in: .month, for: nextMonth.date(calendar: calendar))?.count ?? 30
        return DayKey(year: nextMonth.year, month: nextMonth.month, day: nextLength)
    }

    /// Whether a commitment moves the boss fight: linked to it, or sharing a meaningful word with it.
    public static func serves(_ commitment: Commitment, _ boss: BossFight?) -> Bool {
        guard let boss else { return false }
        if boss.quests.contains(commitment.id) {
            return true
        }
        return !keywords(boss.title).isDisjoint(with: keywords(commitment.title))
    }

    /// Lowercased words of 4+ letters that carry meaning.
    static func keywords(_ text: String) -> Set<String> {
        let words = text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return Set(words.filter { $0.count >= 4 && !stopwords.contains($0) }.map(stem))
    }

    private static func stem(_ word: String) -> String {
        for suffix in ["ing", "es", "s", "ed"] where word.hasSuffix(suffix) && word.count - suffix.count >= 4 {
            return String(word.dropLast(suffix.count))
        }
        return word
    }

    private static let stopwords: Set<String> = [
        "this", "that", "with", "from", "have", "will", "your", "about", "into", "every", "each", "today", "tomorrow",
        "week", "month", "year", "day", "daily", "morning", "evening", "night", "first", "minutes", "hour", "hours",
        "more", "less", "make", "just", "some", "them", "then", "than", "what", "when", "where", "which", "while",
    ]

    /// Days left in the fight, counting today. 0 once it has ended.
    public static func daysLeft(_ boss: BossFight, today: DayKey, calendar: Calendar) -> Int {
        guard today <= boss.endsOn else { return 0 }
        let start = calendar.startOfDay(for: today.date(calendar: calendar))
        let end = calendar.startOfDay(for: boss.endsOn.date(calendar: calendar))
        return (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1
    }

    /// Quests done for the fight so far (each Done answer on a serving commitment counts once).
    public static func hits(_ boss: BossFight, in state: LifeState) -> Int {
        state.commitments.filter { serves($0, boss) }.reduce(0) { total, commitment in
            total + commitment.history.count(where: { $0.outcome == .done && $0.day >= boss.startsOn && $0.day <= boss.endsOn })
        }
    }

    /// Ends the current fight and files it.
    public static func end(_ game: inout Game, result: BossFight.Result) {
        guard var boss = game.boss else { return }
        boss.result = result
        game.pastBosses.append(boss)
        game.boss = nil
    }

    /// Starts a new fight, replacing (and filing) any current one.
    public static func start(_ game: inout Game, title: String, today: DayKey, endsOn: DayKey? = nil, calendar: Calendar) {
        let title = title.trimmed
        guard !title.isEmpty else { return }
        if let boss = game.boss, boss.result == nil {
            game.pastBosses.append(boss)
        }
        game.boss = BossFight(title: title, startsOn: today, endsOn: endsOn ?? defaultEnd(from: today, calendar: calendar))
    }
}
