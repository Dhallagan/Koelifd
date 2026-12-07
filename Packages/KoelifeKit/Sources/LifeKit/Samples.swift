import Core
import Foundation

/// Realistic sample content for previews, screenshots and seeded states.
public enum Samples {
    public static let antiVision = [
        "av1": "A low hum of boredom. Every Monday feels like the last one.",
        "av2": "That I don't have time to write. Then I scroll for two hours.",
        "av3": "Same desk at 45, scrolling through the best hours, telling myself next year.",
    ]

    public static let vision = [
        "v1": "I write every morning, work for myself, and have my evenings back.",
        "v2": "Up at 6:30, phone in the kitchen, 2 hours of writing before anyone needs me.",
    ]

    /// A reply pasted from ChatGPT for the "What your AI knows" import (spec 0004).
    public static let aboutYou = """
    ## Who you are now
    A product designer at a fintech company, living in Denver, writing on the side when you can.

    ## What you keep tolerating
    You call the job "fine" and spend most evenings on your phone.

    ## What your behavior says you want
    Safety. You plan essays for weeks and publish none, which keeps you safe from judgment.

    ## The life you're drifting into
    Same desk at 45, telling yourself next year is the year.

    ## The life you want
    Writing every morning and earning from your own work.

    ## Goals and projects
    Publish a newsletter and leave the job within a year.

    ## What gets in your way
    Perfectionism, and scrolling after 9pm.

    ## What you won't sacrifice
    Sundays with your family.

    ## Three moves for the next 24 hours
    1. Publish your oldest draft by 9pm
    2. Put your phone in the kitchen at 9pm
    3. Tell one friend about the newsletter by 6pm
    """

    public static func plan() -> PlanDraft {
        PlanDraft(
            identity: "I am a writer who ships, not someone who waits to feel ready.",
            yearGoal: "Leave the job and earn from my writing",
            monthFocus: "Publish 4 essays and apply to 3 remote roles",
            commitments: [
                "Write 500 words every day at 9am",
                "Phone in the kitchen until 9 every day at 9:05am",
                "Apply to Stripe by Friday at 6pm",
            ]
        )
    }

    public static let planReply = """
    IDENTITY: I am a writer who ships, not someone who waits to feel ready.
    GOAL: Leave the job and earn from my writing
    FOCUS: Publish 4 essays and apply to 3 remote roles
    COMMIT: Write 500 words every day at 9am
    COMMIT: Phone in the kitchen until 9 every day at 9:05am
    """

    public static let pathReply = """
    JUMP: Learn how angel deals work
    WHY: You can read a term sheet and explain a SAFE without Googling.
    FIRST: Read 3 real term sheets by Sunday
    JUMP: Save a $25k investing fund
    WHY: Money you can lose without changing your life.
    FIRST: Move $500 into a separate account every month
    JUMP: Join a syndicate
    WHY: You see real deals every week.
    FIRST: Apply to 2 angel syndicates this week
    JUMP: Write your first $1k check
    WHY: You've invested in a company you'd tell a friend about.
    FIRST: Pick one syndicate deal and write a one-page memo
    JUMP: Build your own deal flow
    WHY: Founders come to you, not only through a syndicate.
    FIRST: Post one thing you learned about investing every week
    """

    public static func investorPath(now: Date) -> PathMap {
        PathMap(
            destination: "An angel investor writing my own checks",
            startingPoint: "Product manager with $40k saved and no deal flow",
            jumps: [
                .init(
                    title: "Learn how angel deals work", detail: "You can read a term sheet without Googling.",
                    firstStep: "Read 3 real term sheets by Sunday", doneAt: now.addingTimeInterval(-5 * 86400)
                ),
                .init(
                    title: "Save a $25k investing fund", detail: "Money you can lose without changing your life.",
                    firstStep: "Move $500 into a separate account every month"
                ),
                .init(
                    title: "Join a syndicate",
                    detail: "You see real deals every week.",
                    firstStep: "Apply to 2 angel syndicates this week"
                ),
                .init(title: "Write your first $1k check", detail: "You've invested in a company you'd tell a friend about."),
                .init(title: "Build your own deal flow", detail: "Founders come to you."),
            ],
            createdAt: now.addingTimeInterval(-10 * 86400)
        )
    }

    /// State for a reset phase (with answers filled so far), or the active coach when nil.
    public static func state(_ phase: ResetPhase?, now: Date, calendar: Calendar = .current) -> LifeState {
        guard let phase else { return activeState(now: now, calendar: calendar) }
        var state = LifeState()
        var reset = ResetSession(startedAt: now.addingTimeInterval(-6 * 3600))
        reset.phase = phase
        switch phase {
        case .morning:
            reset.answers = ["av1": antiVision["av1"] ?? ""]
        case .day:
            reset.answers = antiVision.merging(vision) { $1 }
            reset.interruptAnswers = ["in1": "Replying to Slack so I don't have to open the cover letter."]
        case .evening, .done:
            reset.answers = antiVision.merging(vision) { $1 }
            reset.blockers = "My phone in bed\nWaiting to feel ready"
            reset.compression = "I'm becoming a writer who ships. I'm going toward a life where my mornings are mine."
            reset.plan = plan()
        }
        state.reset = reset
        return state
    }

    /// A finished reset with a few days of history and an active coach thread.
    public static func activeState(now: Date, calendar: Calendar = .current) -> LifeState {
        var state = LifeState()
        var reset = ResetSession(startedAt: now.addingTimeInterval(-12 * 86400))
        reset.answers = antiVision.merging(vision) { $1 }
        reset.plan = plan()
        state.reset = reset
        let start = now.addingTimeInterval(-12 * 86400)
        ResetFlow.finish(&state, at: start, calendar: calendar)
        let today = DayKey(now, calendar: calendar)
        // Give the habits some history: mostly done, a recent slip on the phone rule.
        for (index, commitment) in state.commitments.enumerated() where commitment.schedule.isRecurring {
            for offset in 1 ... 11 {
                let day = today.adding(days: -offset, calendar: calendar)
                let outcome: Outcome = (index == 1 && offset <= 3) ? .notToday : .done
                Agenda.record(outcome, for: commitment.id, on: day, at: day.date(calendar: calendar), in: &state)
            }
        }
        state.thread.removeAll()
        state.coach = CoachMemory()
        CoachEngine.refresh(&state, at: now, calendar: calendar)
        PathPlanner.set(investorPath(now: now), in: &state, at: now, calendar: calendar)
        return state
    }
}
