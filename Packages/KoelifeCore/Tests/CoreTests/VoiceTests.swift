import Core
import Foundation
import Testing

@Suite("Koe's voice: the user's words said back as \"you\"")
struct VoiceTests {
    @Test("First person turns into second person, the rest stays as written")
    func secondPerson() {
        #expect(Voice.secondPerson("work for myself") == "work for yourself")
        #expect(Voice.secondPerson("Spend one hour on my own thing") == "Spend one hour on your own thing")
        #expect(Voice.secondPerson("stay close to the people I love") == "stay close to the people you love")
        #expect(Voice.secondPerson("I'm tired by 3pm") == "You're tired by 3pm")
        #expect(Voice.secondPerson("I am done. My turn") == "You are done. Your turn")
        #expect(Voice.secondPerson("call mom, it\u{2019}s on me, I\u{2019}ll go") == "call mom, it\u{2019}s on you, you\u{2019}ll go")
        // Words that only contain the letters stay put.
        #expect(Voice.secondPerson("Myrtle Beach in my imagination") == "Myrtle Beach in your imagination")
        #expect(Voice.secondPerson("Apply for the Stripe job") == "Apply for the Stripe job")
    }

    @Test("Check-in questions ask about \"your\" thing, not \"my\" thing")
    func checkIn() {
        let move = Commitment(title: "Spend one hour on my own thing", schedule: .daily, createdAt: at(2026, 12, 1))
        let item = Agenda.Item(commitment: move, missedInARow: 0, answeredToday: nil, isOverdue: false)
        #expect(CheckInVoice.question(for: item) == "Did you spend one hour on your own thing today?")
        let slipped = Agenda.Item(commitment: move, missedInARow: 1, answeredToday: nil, isOverdue: false)
        #expect(CheckInVoice.question(for: slipped) == "Did you spend one hour on your own thing today? It slipped yesterday.")
        let phone = CommitmentParser.Draft(title: "Put my phone in the kitchen", schedule: .daily, checkInTime: TimeOfDay(hour: 21))
        #expect(Jump.checkInPreview(for: phone) == "Did you put your phone in the kitchen today?")
    }

    @Test("The jump's first message says \"work for yourself\"")
    func firstMessage() {
        var state = LifeState()
        ResetFlow.finishJump(
            &state, autopilot: ["ap.desk"], wants: ["w.own", "w.people"],
            firstMove: "Spend one hour on my own thing every Saturday", at: at(2026, 12, 2, 10), calendar: utc
        )
        let first = state.thread.first?.text ?? ""
        #expect(first.hasPrefix("You said you want to work for yourself and stay close to the people you love."))
        #expect(!first.contains("myself"))
        // The direction keeps the user's own voice.
        #expect(state.direction.vision.contains("work for myself"))
    }

    @Test("Koe's summaries of you read back as your own words")
    func firstPerson() {
        #expect(Voice.firstPerson("You want to work for yourself.") == "I want to work for myself.")
        #expect(Voice.firstPerson("Your evenings are yours") == "My evenings are mine")
        #expect(Voice.firstPerson("You could end up where you are now, and you were warned")
            == "I could end up where I am now, and I was warned")
        #expect(Voice.firstPerson("Nobody calls you back") == "Nobody calls me back")
        #expect(Voice.firstPerson("You\u{2019}re tired by 3pm") == "I\u{2019}m tired by 3pm")
        #expect(Voice.firstPerson("I write every morning") == "I write every morning")
        #expect(Voice.firstPerson("In ten years, you could still be stuck in traffic")
            == "In ten years, I could still be stuck in traffic")
    }
}
