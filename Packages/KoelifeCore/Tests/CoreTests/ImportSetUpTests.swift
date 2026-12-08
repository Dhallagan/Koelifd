import Core
import Foundation
import Testing

@Suite("The ChatGPT/Claude import sets up Koe")
struct ImportSetUpTests {
    /// A reply to the current prompt, bold-numbered the way ChatGPT often writes headings.
    private let reply = """
    Here's an honest profile.

    **1. Who you are now**
    A designer in Denver who writes on the side.

    **2. What you keep tolerating**
    Evenings on your phone.

    **3. The life you're drifting into**
    Same desk at 45.

    **4. The life you want**
    Writing every morning and earning from your own work.

    **5. Goals and projects**
    - Launch the newsletter
    - Leave the job within a year

    **6. Who you're becoming**
    "I am someone who ships before I feel ready."

    **7. One goal for this year**
    Earn $2k a month from writing.

    **8. This month's project**
    Publish four essays.

    **9. Three moves for the next 24 hours**
    1. Publish your oldest draft by 9pm
    2. Put your phone in the kitchen at 9pm
    3. Tell one friend about the newsletter
    """

    /// A reply to the older prompt: no becoming, year goal or month headings.
    private let olderReply = """
    ## The life you're drifting into
    Same desk at 45.
    ## The life you want
    Writing every morning.
    ## Goals and projects
    1. Launch the newsletter
    2. Leave the job within a year
    ## Three moves for the next 24 hours
    - Write 500 words by 9pm
    """

    @Test("The prompt asks for the three new headings")
    func prompt() {
        for heading in [AboutYouImport.Heading.becoming, .yearGoal, .monthProject] {
            #expect(AboutYouImport.prompt.contains("\(heading.rawValue.uppercased()):"))
        }
    }

    @Test("Bold numbered headings parse, new ones included")
    func parses() {
        let about = AboutYou(text: reply, importedAt: at(2026, 12, 8))
        #expect(about.sections.count == 9)
        #expect(about.moves.count == 3)
    }

    @Test("The import maps to Koe's direction")
    func direction() {
        let direction = AboutYou(text: reply, importedAt: at(2026, 12, 8)).direction
        #expect(direction.identity == "I am someone who ships before I feel ready.")
        #expect(direction.vision == "Writing every morning and earning from your own work.")
        #expect(direction.antiVision == "Same desk at 45.")
        #expect(direction.yearGoal == "Earn $2k a month from writing.")
        #expect(direction.currentFocus == "Publish four essays.")
    }

    @Test("Older replies fall back to the closest parts")
    func olderDirection() {
        let direction = AboutYou(text: olderReply, importedAt: at(2026, 12, 8)).direction
        // No explicit "who you're becoming": no identity, rather than a paragraph about wants.
        #expect(direction.identity.isEmpty)
        #expect(direction.yearGoal == "Launch the newsletter.")
        #expect(direction.currentFocus == "Leave the job within a year.")
    }

    @Test("Before onboarding, Set up Koe finishes onboarding with the plan and a first message")
    func setUpFresh() {
        var state = LifeState()
        #expect(ResetFlow.importAboutYou(reply, into: &state, at: at(2026, 12, 8, 10)))
        let created = ResetFlow.setUpFromImport(&state, at: at(2026, 12, 8, 10), calendar: utc)
        #expect(state.hasStarted)
        #expect(created.count == 3)
        #expect(state.commitments.count == 3)
        // "Tell one friend…" has no date: it's due today, the next 24 hours.
        #expect(state.commitments[2].schedule == .once(due: day(2026, 12, 8)))
        #expect(state.direction.yearGoal == "Earn $2k a month from writing.")
        #expect(state.thread.first?.text.hasPrefix("Who you're becoming: \u{201C}I am someone who ships before I feel ready.") == true)
        #expect(state.thread.last?.kind == .added(commitmentIDs: created.map(\.id), undone: false))
    }

    @Test("After onboarding, it updates the direction and skips moves already in the list")
    func setUpAgain() {
        var state = started([Commitment(title: "Publish your oldest draft", createdAt: at(2026, 12, 1))])
        state.direction = Direction(identity: "I am a writer.", vision: "Old vision", yearGoal: "Old goal")
        ResetFlow.importAboutYou(olderReply, into: &state, at: at(2026, 12, 8, 10))
        let before = state.thread.count
        let created = ResetFlow.setUpFromImport(&state, at: at(2026, 12, 8, 10), calendar: utc)
        #expect(created.map(\.title) == ["Write 500 words"])
        #expect(state.direction.vision == "Writing every morning.")
        #expect(state.direction.yearGoal == "Launch the newsletter.")
        #expect(state.thread.count == before + 2)
        #expect(state.thread[before].text.hasPrefix("Updated your plan from what your AI knows"))
        // Run twice: nothing new to add.
        #expect(ResetFlow.setUpFromImport(&state, at: at(2026, 12, 8, 11), calendar: utc).isEmpty)
    }

    @Test("Blank imported fields keep what was there")
    func filled() {
        let old = Direction(identity: "I am a writer.", vision: "v", antiVision: "a", yearGoal: "y", currentFocus: "m")
        #expect(old.filled(from: Direction(vision: "new v")) == Direction(
            identity: "I am a writer.", vision: "new v", antiVision: "a", yearGoal: "y", currentFocus: "m"
        ))
    }

    @Test("A move with two actions keeps both, each due today when undated")
    func twoActionsInOneMove() {
        let about = AboutYou(
            text: "## Three moves for the next 24 hours\n1. Write 500 words by 9pm and send the draft by 10pm\n2. Call mom",
            importedAt: at(2026, 12, 8, 10)
        )
        let plan = ResetFlow.importPlan(about, for: LifeState(), at: at(2026, 12, 8, 10), calendar: utc)
        let titles = plan.moves.map { $0.title.lowercased() }
        #expect(titles.contains { $0.hasPrefix("write 500 words") })
        #expect(titles.contains { $0.hasPrefix("send the draft") })
        #expect(titles.contains { $0.hasPrefix("call mom") })
        for move in plan.moves {
            if case let .once(due) = move.schedule {
                #expect(due == day(2026, 12, 8))
            }
        }
    }

    @Test("Underlined and bold headings with an inline answer still count")
    func inlineMarkedHeadings() {
        let reply = """
        __The life you want__: Writing every morning.
        **Three moves for the next 24 hours**: Call mom by 6pm
        """
        let about = AboutYou(text: reply, importedAt: at(2026, 12, 8, 10))
        #expect(about.section(.wanting) == "Writing every morning.")
        #expect(about.moves == ["Call mom by 6pm"])
    }

    @Test("A time written first becomes the check-in time; a time already past today means tomorrow")
    func leadingTimes() {
        #expect(AboutYouImport.timeLast("12:30 pm \u{2014} Choose one 90-day outcome") == "Choose one 90-day outcome at 12:30 pm")
        #expect(AboutYouImport.timeLast("7:00 am - Train for 45 minutes") == "Train for 45 minutes at 7:00 am")
        #expect(AboutYouImport.timeLast("Call mom by 6pm") == "Call mom by 6pm")
        let about = AboutYou(text: """
        ## Three moves for the next 24 hours
        1. 12:30 pm \u{2014} Choose one 90-day outcome
        2. 7:00 am \u{2014} Train for 45 minutes
        """, importedAt: at(2026, 12, 8, 10))
        let plan = ResetFlow.importPlan(about, for: LifeState(), at: at(2026, 12, 8, 10), calendar: utc)
        #expect(plan.moves.count == 2)
        #expect(plan.moves[0].title.hasPrefix("Choose one 90-day outcome"))
        #expect(!plan.moves[0].title.contains("12:30"))
        #expect(plan.moves[0].checkInTime == TimeOfDay(hour: 12, minute: 30))
        #expect(plan.moves[0].schedule == .once(due: day(2026, 12, 8)))
        #expect(plan.moves[1].checkInTime == TimeOfDay(hour: 7))
        #expect(plan.moves[1].schedule == .once(due: day(2026, 12, 9)))
    }

    @Test("Identity is first person; without one, Koe quotes the first sentence of the vision")
    func firstMessageWording() {
        #expect(AboutYouImport.identityStatement("You are someone who ships.") == "I am someone who ships.")
        #expect(AboutYouImport.identityStatement("I am calm.") == "I am calm.")
        var state = LifeState()
        let reply = """
        ## The life you want
        You want to be around ambitious people. You want customer-facing work and leadership.
        ## Three moves for the next 24 hours
        1. Call three decision-makers by 6pm
        """
        #expect(ResetFlow.importAboutYou(reply, into: &state, at: at(2026, 12, 8, 10)))
        ResetFlow.setUpFromImport(&state, at: at(2026, 12, 8, 10), calendar: utc)
        let first = state.thread.first?.text ?? ""
        #expect(first.hasPrefix("The life we're building: You want to be around ambitious people.\n"))
        #expect(!first.contains("Your AI says"))
    }
}
