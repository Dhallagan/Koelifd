import Core
import Foundation
import Testing

private let fence = String(repeating: "`", count: 3)

/// Replies shaped like what ChatGPT and Claude return for the fixed template: a code block, labels in
/// capitals, moves as "time — action". The persona is made up.
@Suite("Fixed-format import replies")
struct RigidImportTests {
    /// ChatGPT: a code block tagged "plaintext", then a follow-up question after the end marker.
    private let chatGPT = """
    \(fence)plaintext
    WHO YOU ARE NOW: A senior product manager in Austin who builds side projects at night and rarely ships them.
    WHAT YOU KEEP TOLERATING: A role you've outgrown and a calendar run by other people's meetings.
    WHAT YOUR BEHAVIOR SAYS YOU WANT: Certainty before you commit. Research feels safer than launching.
    THE LIFE YOU'RE DRIFTING INTO: Same title, a folder of half-built apps, and a vague sense you missed your window.
    THE LIFE YOU WANT: Running your own profitable software product, fit, and free to work from anywhere.
    GOALS AND PROJECTS: A scheduling app for clinics; getting back to training five days a week.
    WHO YOU'RE BECOMING: I am someone who ships before I feel ready.
    ONE GOAL FOR THIS YEAR: Reach $10K a month from your own software.
    THIS MONTH'S PROJECT: Get the clinic app to five paying users.
    WHAT GETS IN YOUR WAY: Perfectionism, and starting new systems instead of finishing old ones.
    WHAT YOU WON'T SACRIFICE: Your health and your closest friendships.
    THREE MOVES FOR THE NEXT 24 HOURS:
    - 12:30 pm — Message three clinic owners and ask for a 15-minute call
    - 6:00 pm — Write the pricing page and publish it unfinished
    - 7:00 am — Train for 45 minutes without changing your program
    END KOELIFE
    \(fence)

    Want me to turn this into a 90-day plan?
    """

    /// Claude: a bare code block, curly apostrophes, en dashes, one part it isn't sure about.
    private let claude = """
    \(fence)
    WHO YOU ARE NOW: You lead a small design team and spend most evenings on client work you don\u{2019}t enjoy.
    WHAT YOU KEEP TOLERATING: Saying yes to every request.
    WHAT YOUR BEHAVIOR SAYS YOU WANT: Approval more than independence.
    THE LIFE YOU\u{2019}RE DRIFTING INTO: Not sure
    THE LIFE YOU WANT: Fewer, better clients and time to paint.
    GOALS AND PROJECTS: A portfolio site you keep redesigning.
    WHO YOU\u{2019}RE BECOMING: You are someone who protects their mornings.
    ONE GOAL FOR THIS YEAR: Cut to three clients who pay double.
    THIS MONTH\u{2019}S PROJECT: Raise your rate with one client.
    WHAT GETS IN YOUR WAY: Fear that saying no will cost you everything.
    WHAT YOU WON\u{2019}T SACRIFICE: Weekends with your kids.
    THREE MOVES FOR THE NEXT 24 HOURS:
    - 9:00 am \u{2013} Email your lowest-paying client your new rate
    - 1 pm \u{2013} Decline one request you'd normally take
    - 8:30 pm \u{2013} Paint for 30 minutes before opening email
    END KOELIFE
    \(fence)
    """

    @Test("A ChatGPT-shaped reply fills every part; the follow-up question after the block is dropped")
    func chatGPTReply() throws {
        let text = try #require(AboutYouImport.clean(chatGPT))
        #expect(!text.contains("90-day plan"))
        #expect(!text.contains(fence))
        let about = AboutYou(text: text, importedAt: at(2026, 12, 8, 10))
        #expect(about.sections.count == AboutYouImport.Heading.allCases.count)
        #expect(about.moves.count == 3)
        #expect(about.section(.yearGoal) == "Reach $10K a month from your own software.")
    }

    @Test("A ChatGPT-shaped reply sets up Koe with the times it gave as check-ins")
    func chatGPTPlan() throws {
        let about = try AboutYou(text: #require(AboutYouImport.clean(chatGPT)), importedAt: at(2026, 12, 8, 10))
        let plan = ResetFlow.importPlan(about, for: LifeState(), at: at(2026, 12, 8, 10), calendar: utc)
        #expect(plan.direction.identity == "I am someone who ships before I feel ready.")
        #expect(plan.direction.yearGoal == "Reach $10K a month from your own software.")
        #expect(plan.direction.currentFocus == "Get the clinic app to five paying users.")
        #expect(plan.moves.count == 3)
        #expect(plan.moves.map(\.checkInTime) == [TimeOfDay(hour: 12, minute: 30), TimeOfDay(hour: 18), TimeOfDay(hour: 7)])
        #expect(plan.moves.map(\.schedule) == [.once(due: day(2026, 12, 8)), .once(due: day(2026, 12, 8)), .once(due: day(2026, 12, 9))])
        #expect(plan.moves.allSatisfy { !$0.title.contains(":") })
    }

    @Test("A Claude-shaped reply parses the same way, curly quotes and 'Not sure' included")
    func claudeReply() throws {
        let about = try AboutYou(text: #require(AboutYouImport.clean(claude)), importedAt: at(2026, 12, 8, 7))
        #expect(about.section(.drifting).isEmpty)
        #expect(about.sections.count == AboutYouImport.Heading.allCases.count - 1)
        let plan = ResetFlow.importPlan(about, for: LifeState(), at: at(2026, 12, 8, 7), calendar: utc)
        #expect(plan.direction.identity == "I am someone who protects their mornings.")
        #expect(plan.direction.yearGoal == "Cut to three clients who pay double.")
        #expect(plan.moves.map(\.checkInTime) == [TimeOfDay(hour: 9), TimeOfDay(hour: 13), TimeOfDay(hour: 20, minute: 30)])
    }

    @Test("The prompt pins the format: code block, no questions, start fresh, end marker")
    func promptRules() {
        let prompt = AboutYouImport.prompt
        #expect(prompt.contains("inside one code block"))
        #expect(prompt.contains("Don't ask me questions"))
        #expect(prompt.contains("start fresh"))
        #expect(prompt.contains(AboutYouImport.endMarker))
        #expect(prompt.contains("pick one, don't list options"))
    }

    @Test("Picking an imported move in the jump keeps its time and the whole action")
    func jumpKeepsTimedMove() {
        var state = LifeState()
        let move = "12:30 pm \u{2014} Message three clinic owners and ask for a 15-minute call"
        #expect(ResetFlow.finishJump(&state, autopilot: [], wants: [], firstMove: move, at: at(2026, 12, 8, 10), calendar: utc))
        let commitment = state.commitments.last
        #expect(commitment?.title == "Message three clinic owners and ask for a 15-minute call")
        #expect(commitment?.checkInTime == TimeOfDay(hour: 12, minute: 30))
        #expect(commitment?.schedule == .once(due: day(2026, 12, 8)))
        #expect(state.commitments.count == 1)
    }

    @Test("Only the leading time sets the check-in; a time inside the action stays text")
    func leadingTimeWins() {
        let draft = AboutYouImport.timedMoveDraft(
            "12:30 pm \u{2014} Book a call for tomorrow at 9am",
            at: at(2026, 12, 8, 10),
            calendar: utc
        )
        #expect(draft?.title == "Book a call for tomorrow at 9am")
        #expect(draft?.checkInTime == TimeOfDay(hour: 12, minute: 30))
        #expect(draft?.schedule == .once(due: day(2026, 12, 8)))
        #expect(AboutYouImport.timedMoveDraft("12 am \u{2014} Sleep", at: at(2026, 12, 8, 10), calendar: utc)?
            .checkInTime == TimeOfDay(hour: 0))
    }

    @Test("Long answers become one short line for Two Futures")
    func briefLines() {
        let vision = "You want to operate among ambitious founders, engineers and executives, building commercially valuable things "
            + "and participating in important decisions. You want customer-facing work."
        #expect(AboutYouImport.brief(vision) == "You want to operate among ambitious founders, engineers and executives.")
        let identity = "I am an ambitious, commercially minded builder who finishes what I starts, creates measurable value, "
            + "earns ownership and deliberately designs a life worth living."
        #expect(AboutYouImport.brief(identity) == "I am an ambitious, commercially minded builder who finishes what I start.")
        let drifting = "On an ordinary Tuesday five years from now, you could still be working in a large institution, "
            + "earning somewhat more money and solving other people's problems."
        #expect(AboutYouImport.brief(drifting) == "You could still be working in a large institution.")
        #expect(AboutYouImport.brief("Ship the app") == "Ship the app.")
        #expect(AboutYouImport.brief("Earn $2.5k per month from writing. Then more.") == "Earn $2.5k per month from writing.")
        #expect(AboutYouImport.brief("") == "")
        #expect(AboutYouImport.brief("I focus on what I keeps") == "I focus on what I keep.")
        // "In ten years," goes like "In five years,", and a cut with no clause break ends in "…", not a full stop.
        #expect(AboutYouImport.brief("In ten years, I could still be sitting in the same weekly meetings, waiting for permission")
            == "I could still be sitting in the same weekly meetings.")
        #expect(AboutYouImport.brief("I could still be sitting in the same weekly status meetings that never seem to end")
            == "I could still be sitting in the same weekly status meetings…")
    }
}
