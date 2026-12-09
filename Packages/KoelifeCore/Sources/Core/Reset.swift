import Foundation

/// The three parts of the one-day reset, plus `done`.
public enum ResetPhase: String, Codable, Sendable, CaseIterable {
    case morning, day, evening, done
}

/// The one-day reset (spec 0001). Answers are keyed by `Prompt.id`.
public struct ResetSession: Codable, Sendable, Equatable {
    public var startedAt: Date
    public var phase: ResetPhase
    /// Index of the morning question being answered.
    public var morningIndex: Int
    public var answers: [String: String]
    public var interruptAnswers: [String: String]
    public var interruptTimes: [Date]
    public var blockers: String
    public var compression: String
    public var plan: PlanDraft
    public var finishedAt: Date?
    /// When a reset started before onboarding was set aside for the 60-second jump. Optional so
    /// files saved before it existed still decode; answers stay so the coach can continue it.
    public var setAsideAt: Date?

    public init(
        startedAt: Date,
        phase: ResetPhase = .morning,
        morningIndex: Int = 0,
        answers: [String: String] = [:],
        interruptAnswers: [String: String] = [:],
        interruptTimes: [Date] = [],
        blockers: String = "",
        compression: String = "",
        plan: PlanDraft = PlanDraft(),
        finishedAt: Date? = nil,
        setAsideAt: Date? = nil
    ) {
        self.startedAt = startedAt
        self.phase = phase
        self.morningIndex = morningIndex
        self.answers = answers
        self.interruptAnswers = interruptAnswers
        self.interruptTimes = interruptTimes
        self.blockers = blockers
        self.compression = compression
        self.plan = plan
        self.finishedAt = finishedAt
        self.setAsideAt = setAsideAt
    }

    /// Started and not finished.
    public var isUnderWay: Bool {
        phase != .done
    }

    public var antiVisionText: String {
        joined(.antiVision)
    }

    public var visionText: String {
        joined(.vision)
    }

    private func joined(_ section: PromptSection) -> String {
        Prompts.morning
            .filter { $0.section == section }
            .compactMap { answers[$0.id]?.trimmed }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    /// The single most vivid line of an answer group, for cards and the coach.
    public static func headline(_ text: String, maxLength: Int = 140) -> String {
        let first = text.split(whereSeparator: \.isNewline).first.map(String.init)?.trimmed ?? ""
        guard first.count > maxLength else { return first }
        let cut = first.prefix(maxLength)
        if let space = cut.lastIndex(of: " ") {
            return String(cut[..<space]) + "…"
        }
        return String(cut) + "…"
    }
}

/// The evening "Build your plan" form.
public struct PlanDraft: Codable, Sendable, Equatable {
    public var identity: String
    public var yearGoal: String
    public var monthFocus: String
    /// Free-text commitments, one per line, parsed with `CommitmentParser`
    /// ("Write 500 words every day at 9am").
    public var commitments: [String]

    public init(identity: String = "", yearGoal: String = "", monthFocus: String = "", commitments: [String] = ["", "", ""]) {
        self.identity = identity
        self.yearGoal = yearGoal
        self.monthFocus = monthFocus
        self.commitments = commitments
    }

    public static let minCommitments = 1
    public static let maxCommitments = 5

    public var filledCommitments: [String] {
        commitments.map(\.trimmed).filter { !$0.isEmpty }
    }

    /// What's missing before the plan can be finished. Empty means ready.
    public var missing: [String] {
        var result: [String] = []
        if identity.isBlank {
            result.append("Write who you're becoming (\"I am…\").")
        }
        if yearGoal.isBlank {
            result.append("Set one goal for this year.")
        }
        if monthFocus.isBlank {
            result.append("Pick this month's focus.")
        }
        let count = filledCommitments.count
        if count < Self.minCommitments {
            result.append("Add at least one thing Koe should hold you to.")
        }
        if count > Self.maxCommitments {
            result.append("Keep it to \(Self.maxCommitments) commitments for now.")
        }
        return result
    }

    public var isReady: Bool {
        missing.isEmpty
    }
}

public enum ResetFlow {
    /// Finishes the reset: writes the direction, creates commitments, starts the coach.
    /// Returns false (and changes nothing) if the plan isn't ready.
    @discardableResult
    public static func finish(_ state: inout LifeState, at now: Date, calendar: Calendar = .current) -> Bool {
        guard var session = state.reset, session.plan.isReady else { return false }
        let parser = CommitmentParser(calendar: calendar)
        let today = DayKey(now, calendar: calendar)
        state.direction = Direction(
            identity: session.plan.identity.trimmed,
            vision: session.visionText,
            antiVision: session.antiVisionText,
            yearGoal: session.plan.yearGoal.trimmed,
            currentFocus: session.plan.monthFocus.trimmed
        )
        var created: [Commitment] = []
        for line in session.plan.filledCommitments {
            let drafts = parser.parse(line, today: today)
            let usable = drafts.isEmpty ? [CommitmentParser.Draft(title: line, schedule: .daily, checkInTime: .evening)] : drafts
            for draft in usable {
                created.append(Commitment(title: draft.title, schedule: draft.schedule, checkInTime: draft.checkInTime, createdAt: now))
            }
        }
        state.commitments += created
        // A repeat reset replaces the direction Koe steers by (the first one seeds it on the next run).
        if state.agentState != nil {
            GameRules.reconcile(&state.koe.game, with: state.direction, today: today, calendar: calendar)
        }
        session.phase = .done
        session.finishedAt = now
        state.reset = session
        state.settings.onboardingDone = true
        CoachEngine.welcome(&state, created: created, at: now, calendar: calendar)
        return true
    }

    /// Sets a reset started before onboarding aside, so the front door opens on the 60-second jump.
    /// Every answer stays; after the jump the coach offers to continue it.
    public static func setAside(_ state: inout LifeState, at now: Date) {
        guard !state.hasStarted, state.reset?.isUnderWay == true else { return }
        state.reset?.setAsideAt = now
    }

    /// Skips the reset and goes straight to the coach.
    public static func skip(_ state: inout LifeState, at now: Date, calendar: Calendar = .current) {
        state.settings.onboardingDone = true
        // This is today's first message; the morning briefing would be a second hello right under it.
        state.coach.lastBriefing = DayKey(now, calendar: calendar)
        state.thread.append(ThreadMessage(
            at: now, author: .coach,
            text: "No reset for now. Tell me what you've been meaning to do, and I'll hold you to it. "
                + "Something like: \"Apply to the Stripe job by Friday, write every morning at 7.\""
        ))
    }
}

public enum PromptSection: String, Codable, Sendable {
    case antiVision, vision, identity, interrupt
}

/// One reset question. Wording is our own, inspired by Dan Koe's "How to fix your entire life in 1 day".
public struct Prompt: Identifiable, Sendable, Hashable {
    public let id: String
    public let section: PromptSection
    public let text: String
    public let placeholder: String

    public init(id: String, section: PromptSection, text: String, placeholder: String = "Write freely. Only you will read this.") {
        self.id = id
        self.section = section
        self.text = text
        self.placeholder = placeholder
    }
}

public enum Prompts {
    /// Morning: 5 anti-vision, 5 vision, 1 identity.
    public static let morning: [Prompt] = [
        Prompt(id: "av1", section: .antiVision, text: "What dull, constant dissatisfaction have you learned to live with?"),
        Prompt(id: "av2", section: .antiVision, text: "What do you complain about again and again, but never change?"),
        Prompt(
            id: "av3", section: .antiVision,
            text: "Nothing changes for five years. Describe an ordinary Tuesday. Where do you wake up? How does your body feel? What do you dread?"
        ),
        Prompt(
            id: "av4",
            section: .antiVision,
            text: "Ten years on, still unchanged. What did you miss? Who stopped expecting more of you?"
        ),
        Prompt(id: "av5", section: .antiVision, text: "Who do you know who is already living that future? What has it cost them?"),
        Prompt(
            id: "v1", section: .vision,
            text: "Forget what seems realistic. If you could snap your fingers, what life would you be living three years from now?"
        ),
        Prompt(id: "v2", section: .vision, text: "Describe an ordinary Tuesday in that life, from waking up to falling asleep."),
        Prompt(id: "v3", section: .vision, text: "What would you have to believe about yourself for that life to feel normal?"),
        Prompt(id: "v4", section: .vision, text: "If you were already that person, what would you do this week?"),
        Prompt(id: "v5", section: .vision, text: "What is one thing that person would stop doing immediately?"),
        Prompt(id: "id1", section: .identity, text: "Finish this sentence as the person you're becoming: I am…", placeholder: "I am…"),
    ]

    /// Daytime autopilot interrupts.
    public static let interrupts: [Prompt] = [
        Prompt(id: "in1", section: .interrupt, text: "What am I avoiding right now by doing what I'm doing?"),
        Prompt(id: "in2", section: .interrupt, text: "If someone watched my last two hours, what would they say I want from life?"),
        Prompt(id: "in3", section: .interrupt, text: "Am I moving toward the life I fear or the life I want?"),
        Prompt(id: "in4", section: .interrupt, text: "What's the most important thing I'm pretending isn't important?"),
        Prompt(id: "in5", section: .interrupt, text: "What would the person I'm becoming do in the next hour?"),
    ]

    public static let blockers = "What's in the way? Fears, habits, places, people. One per line."
    public static let compression = "In one to three sentences: who are you becoming, and where are you going?"

    public static func prompt(id: String) -> Prompt? {
        (morning + interrupts).first { $0.id == id }
    }
}
