import Core
import Foundation
import Testing

@Suite("Brain dump")
struct BrainDumpTests {
    let wednesday = day(2026, 12, 2)

    @Test("A rambling dump keeps the to-dos and the thoughts apart")
    func ramble() {
        let text = """
        Okay um so I need to call mom tomorrow. I'm honestly stressed about money right now. \
        Apply to Stripe by Friday, and write every morning at 7. You know, I keep scrolling at night and I hate it.
        """
        let sorted = BrainDump.sort(text, today: wednesday, calendar: utc)
        #expect(sorted.commitments.map(\.title) == ["Call mom", "Apply to Stripe", "Write"])
        #expect(sorted.commitments[0].schedule == .once(due: day(2026, 12, 3)))
        #expect(sorted.commitments[2].schedule == .daily)
        #expect(sorted.thoughts.contains { $0.contains("stressed about money") })
        #expect(sorted.thoughts.contains { $0.contains("scrolling at night") })
    }

    @Test("Intent plus a when counts even without a known verb")
    func intentAndWhen() {
        let sorted = BrainDump.sort("I have to sort out the car insurance by Friday", today: wednesday, calendar: utc)
        #expect(sorted.commitments.count == 1)
    }

    @Test("“I have to” starts a to-do, and splits two of them")
    func haveTo() {
        #expect(BrainDump.sort("I have to call mom.", today: wednesday, calendar: utc).commitments.map(\.title) == ["Call mom"])
        let two = BrainDump.sort(
            "I have to call mom tomorrow and I have to submit application by Friday", today: wednesday, calendar: utc
        )
        #expect(two.commitments.count == 2)
        #expect(two.commitments.last?.schedule == .once(due: day(2026, 12, 4)))
    }

    @Test("Filler-only and very short fragments are dropped, not kept as thoughts")
    func filler() {
        let sorted = BrainDump.sort("Um. Uh, okay. Yeah.", today: wednesday, calendar: utc)
        #expect(sorted == BrainDump.Sorted())
    }

    @Test("Thoughts are echoed back as one coach message, capped at six")
    func keepThoughts() {
        var state = started()
        CoachEngine.keepThoughts((1 ... 8).map { "Thought number \($0)" }, in: &state, at: at(2026, 12, 2))
        #expect(state.thread.count == 1)
        #expect(state.thread[0].text.components(separatedBy: "\n").count == 7)
    }

    @Test("A spoken 'p.m.' doesn't split the sentence or lose the evening time")
    func dottedMeridiem() {
        let sorted = BrainDump.sort("Call mom tomorrow at 9 p.m. after dinner.", today: wednesday, calendar: utc)
        #expect(sorted.commitments.count == 1)
        #expect(sorted.commitments.first?.checkInTime == TimeOfDay(hour: 21))
        #expect(sorted.commitments.first?.title.hasSuffix(" p") == false)
    }

    @Test("A decimal isn't a sentence end")
    func decimal() {
        let sorted = BrainDump.sort("Run 3.5 miles every morning at 7am.", today: wednesday, calendar: utc)
        #expect(sorted.commitments.map(\.title) == ["Run 3.5 miles"])
        #expect(sorted.commitments.first?.schedule == .daily)
        #expect(sorted.commitments.first?.checkInTime == TimeOfDay(hour: 7))
        #expect(sorted.thoughts.isEmpty)
    }
}
