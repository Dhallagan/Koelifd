import Foundation

/// One tap-to-pick answer in the 60-second jump.
public struct JumpOption: Identifiable, Sendable, Hashable {
    public let id: String
    /// What the chip says ("Scrolling the best hours away").
    public let label: String
    /// How it reads in a sentence about you ("scrolling the best hours away").
    public let phrase: String
    /// First moves this pick suggests, in `CommitmentParser` form ("Write 500 words every day").
    public let moves: [String]

    public init(id: String, label: String, phrase: String, moves: [String] = []) {
        self.id = id
        self.label = label
        self.phrase = phrase
        self.moves = moves
    }
}

/// The 60-second jump (docs/specs/0003-sixty-second-jump.md): the front door before the full reset.
/// Tap-only answers, a Two Futures card in your own picks, and one first move Koe checks on.
/// The ideas follow the reset's anti-vision / vision / identity; the wording is our own.
public enum Jump {
    public static let maxPicks = 3

    /// "Nothing changes for five years. Where are you?"
    public static let autopilot: [JumpOption] = [
        JumpOption(id: "ap.desk", label: "Same job, same desk", phrase: "same job, same desk"),
        JumpOption(id: "ap.scroll", label: "Scrolling the best hours away", phrase: "scrolling the best hours away"),
        JumpOption(id: "ap.tired", label: "Tired by 3pm", phrase: "tired by 3pm"),
        JumpOption(id: "ap.nextyear", label: "Always \u{201C}next year\u{201D}", phrase: "saying \u{201C}next year\u{201D} again"),
        JumpOption(id: "ap.money", label: "Money stays tight", phrase: "money still tight"),
        JumpOption(id: "ap.people", label: "Drifting from people", phrase: "drifting from the people I love"),
    ]

    /// "What do you want instead?"
    public static let wants: [JumpOption] = [
        JumpOption(
            id: "w.own", label: "Work for myself", phrase: "work for myself",
            moves: ["Spend one hour on my own thing every Saturday", "Write down 10 business ideas by Friday"]
        ),
        JumpOption(
            id: "w.make", label: "Make things every day", phrase: "make things every day",
            moves: ["Make something for 30 minutes every day", "Write 500 words every day"]
        ),
        JumpOption(
            id: "w.body", label: "A strong body", phrase: "have a strong body",
            moves: ["Walk 30 minutes every day", "Work out every Monday, Wednesday and Friday"]
        ),
        JumpOption(
            id: "w.money", label: "Real money", phrase: "earn real money",
            moves: ["Ask for one paid project by Friday", "Learn one skill people pay for, 30 minutes every day"]
        ),
        JumpOption(
            id: "w.evenings", label: "Evenings that are mine", phrase: "have evenings that are mine",
            moves: ["Put my phone in the kitchen every night at 9pm", "Be done with work every weekday at 7pm"]
        ),
        JumpOption(
            id: "w.people", label: "People I love, close", phrase: "stay close to the people I love",
            moves: ["Call someone I love every Sunday", "Plan one dinner with friends by Saturday"]
        ),
    ]

    public static func options(_ ids: [String], in list: [JumpOption]) -> [JumpOption] {
        ids.compactMap { id in list.first { $0.id == id } }
    }

    /// Up to three first moves for the picked wants, one from each pick first.
    public static func suggestedMoves(for wantIDs: [String], limit: Int = 3) -> [String] {
        let picked = options(wantIDs, in: wants)
        let source = picked.isEmpty ? Array(wants.prefix(2)) : picked
        var result: [String] = []
        var pass = 0
        while result.count < limit {
            var added = false
            for option in source where pass < option.moves.count && result.count < limit {
                result.append(option.moves[pass])
                added = true
            }
            if !added {
                break
            }
            pass += 1
        }
        return result
    }

    /// The first-move list: up to two moves from the ChatGPT/Claude import (spec 0004) first, then
    /// the suggestions for the picks, without repeats.
    public static func moves(for wantIDs: [String], imported: [String]) -> [String] {
        var result: [String] = []
        for move in imported.map(\.trimmed).filter({ !$0.isEmpty }).prefix(2) + suggestedMoves(for: wantIDs)
            where !result.contains(where: { $0.caseInsensitiveCompare(move) == .orderedSame })
        {
            result.append(move)
        }
        return result
    }

    /// "a, b and c" from phrases.
    public static func sentence(_ phrases: [String]) -> String {
        let parts = phrases.map(\.trimmed).filter { !$0.isEmpty }
        switch parts.count {
        case 0: return ""
        case 1: return parts[0]
        default: return parts.dropLast().joined(separator: ", ") + " and " + parts[parts.count - 1]
        }
    }

    /// Old you, in one line: picks plus anything said in your own words.
    public static func oldYou(_ ids: [String], own: String = "") -> String {
        let text = sentence(options(ids, in: autopilot).map(\.phrase) + [own])
        return text.isEmpty ? "" : text.prefix(1).uppercased() + text.dropFirst()
    }

    /// New you, in one line.
    public static func newYou(_ ids: [String], own: String = "") -> String {
        let text = sentence(options(ids, in: wants).map(\.phrase) + [own])
        return text.isEmpty ? "" : "I " + text
    }

    /// The check-in Koe will send for a first move, for the soft ask's preview.
    public static func checkInPreview(for draft: CommitmentParser.Draft) -> String {
        let action = CheckInVoice.lowerFirst(Voice.secondPerson(draft.title.trimmed))
        return "Did you \(action)\(draft.schedule.isRecurring ? " today" : "")?"
    }

    /// "I am someone who …" from the wants, for the coach's daily reminder.
    public static func identity(_ ids: [String], own: String = "") -> String {
        let text = sentence(options(ids, in: wants).map(\.phrase) + [own])
        return text.isEmpty ? "" : "I am someone who chose to " + text + "."
    }
}

public extension ResetFlow {
    /// Finishes the 60-second jump: writes the direction from the picks, adds the first move as a
    /// commitment and starts the coach with a first message that quotes the picks.
    /// Returns false (and changes nothing) when there is no first move.
    @discardableResult
    static func finishJump(
        _ state: inout LifeState,
        autopilot: [String],
        wants: [String],
        ownAutopilot: String = "",
        ownWant: String = "",
        firstMove: String,
        at now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        let move = firstMove.trimmed
        guard !move.isEmpty else { return false }
        let today = DayKey(now, calendar: calendar)
        // An imported "12:30 pm — action" keeps its time and the whole action.
        let draft = AboutYouImport.timedMoveDraft(move, at: now, calendar: calendar)
            ?? CommitmentParser(calendar: calendar).parse(move, today: today).first
            ?? CommitmentParser.Draft(title: move, schedule: .daily, checkInTime: .evening)
        let commitment = Commitment(title: draft.title, schedule: draft.schedule, checkInTime: draft.checkInTime, createdAt: now)

        let vision = Jump.newYou(wants, own: ownWant)
        state.direction = Direction(
            identity: Jump.identity(wants, own: ownWant),
            vision: vision,
            antiVision: Jump.oldYou(autopilot, own: ownAutopilot),
            yearGoal: state.direction.yearGoal,
            currentFocus: state.direction.currentFocus
        )
        state.commitments.append(commitment)
        state.settings.onboardingDone = true

        var lines: [String] = []
        // The picks are in the user's voice ("work for myself"); Koe says them back in its own.
        let wanted = Voice.secondPerson(Jump.sentence(Jump.options(wants, in: Jump.wants).map(\.phrase) + [ownWant]))
        if !wanted.isEmpty {
            lines.append("You said you want to \(wanted). That's the life we're building.")
        }
        lines.append(
            "I'll ask about \u{201C}\(commitment.shortTitle)\u{201D} at \(commitment.checkInTime). That's the whole job today."
        )
        lines.append("Answer with Done, Tomorrow or Drop. Tell me anything else you'll do and I'll hold you to it too.")
        state.thread.append(ThreadMessage(at: now, author: .coach, text: lines.joined(separator: "\n")))
        state.thread.append(ThreadMessage(
            at: now, author: .coach, text: "", kind: .added(commitmentIDs: [commitment.id], undone: false)
        ))
        // This is today's first message; a morning briefing right under it would be a second hello.
        state.coach.lastBriefing = today
        return true
    }
}
