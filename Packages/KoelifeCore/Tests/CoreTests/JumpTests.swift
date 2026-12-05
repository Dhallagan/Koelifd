import Core
import Foundation
import Testing

@Suite("60-second jump")
struct JumpTests {
    @Test("Old you and new you read as sentences from the picks")
    func lines() {
        #expect(Jump.oldYou(["ap.desk", "ap.scroll"]) == "Same job, same desk and scrolling the best hours away")
        let newYou = Jump.newYou(["w.own", "w.make", "w.evenings"])
        #expect(newYou == "I work for myself, make things every day and have evenings that are mine")
        #expect(Jump.newYou([], own: "move to Lisbon") == "I move to Lisbon")
        #expect(Jump.oldYou([]) == "")
        #expect(Jump.identity(["w.body"]) == "I am someone who chose to have a strong body.")
    }

    @Test("Suggested moves take one from each pick first, up to three")
    func moves() {
        let moves = Jump.suggestedMoves(for: ["w.make", "w.evenings"])
        #expect(moves == [
            "Make something for 30 minutes every day", "Put my phone in the kitchen every night at 9pm", "Write 500 words every day",
        ])
        #expect(Jump.suggestedMoves(for: []).count == 3)
        #expect(Jump.suggestedMoves(for: ["w.body", "w.money", "w.people", "w.own"]).count == 3)
    }

    @Test("Every want suggests at least one move the parser understands")
    func movesParse() {
        let parser = CommitmentParser(calendar: utc)
        for option in Jump.wants {
            #expect(!option.moves.isEmpty)
            for move in option.moves {
                #expect(!parser.parse(move, today: day(2026, 12, 2)).isEmpty, "\(move)")
            }
        }
        // An evening habit is checked on after it's due, not at the 6 PM default.
        let phone = parser.parse("Put my phone in the kitchen every night at 9pm", today: day(2026, 12, 2))
        #expect(phone.first?.checkInTime == TimeOfDay(hour: 21))
        #expect(phone.first?.schedule == .daily)
    }

    @Test("Finishing the jump starts the coach with direction, one commitment and a first message")
    func finish() {
        var state = LifeState()
        let finished = ResetFlow.finishJump(
            &state, autopilot: ["ap.scroll"], wants: ["w.make"], firstMove: "Write 500 words every day",
            at: at(2026, 12, 2, 10), calendar: utc
        )
        #expect(finished)
        #expect(state.hasStarted)
        #expect(state.direction.antiVision == "Scrolling the best hours away")
        #expect(state.direction.vision == "I make things every day")
        #expect(state.commitments.count == 1)
        #expect(state.commitments[0].schedule == .daily)
        #expect(state.thread.first?.text.hasPrefix("You said you want to make things every day.") == true)
        #expect(state.thread.last?.kind == .added(commitmentIDs: [state.commitments[0].id], undone: false))
        // No second hello from the morning briefing right under the first message.
        let before = state.thread.count
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 11), calendar: utc)
        #expect(!state.thread.dropFirst(before).contains { $0.text.hasPrefix("Morning") })
    }

    @Test("No first move, no finish")
    func needsMove() {
        var state = LifeState()
        #expect(!ResetFlow.finishJump(&state, autopilot: [], wants: [], firstMove: "  ", at: at(2026, 12, 2), calendar: utc))
        #expect(!state.hasStarted)
        #expect(state.thread.isEmpty)
    }

    @Test("A full reset later replaces the jump's direction and keeps the first move")
    func deeperLater() {
        var state = LifeState()
        ResetFlow.finishJump(
            &state, autopilot: [], wants: ["w.body"], firstMove: "Walk 30 minutes every day", at: at(2026, 12, 2), calendar: utc
        )
        var session = ResetSession(startedAt: at(2026, 12, 3), phase: .evening)
        session.answers["v1"] = "Strong, rested, building my own studio."
        session.plan = PlanDraft(
            identity: "I am a builder", yearGoal: "Launch the studio", monthFocus: "First client",
            commitments: ["Pitch one client by Friday"]
        )
        state.reset = session
        #expect(ResetFlow.finish(&state, at: at(2026, 12, 3, 20), calendar: utc))
        #expect(state.direction.identity == "I am a builder")
        #expect(state.commitments.count == 2)
    }
}

@Suite("60-second jump: notifications")
struct JumpNotificationTests {
    @Test("A full reset started after the jump still schedules its autopilot checks")
    func interruptsAfterJump() {
        var state = LifeState()
        ResetFlow.finishJump(
            &state, autopilot: [], wants: ["w.make"], firstMove: "Write 500 words every day", at: at(2026, 12, 2, 8), calendar: utc
        )
        var session = ResetSession(startedAt: at(2026, 12, 2, 9), phase: .day)
        session.interruptTimes = [at(2026, 12, 2, 11), at(2026, 12, 2, 14)]
        state.reset = session
        let plan = NotificationPlanner.plan(for: state, from: at(2026, 12, 2, 10), calendar: utc)
        #expect(plan.filter { $0.category == .interrupt }.count == 2)
        #expect(plan.contains { $0.category == .checkIn })
        #expect(plan.count <= NotificationPlanner.limit)
    }
}

@Suite("60-second jump: check-in preview")
struct JumpPreviewTests {
    @Test("The soft ask previews the real check-in wording")
    func preview() {
        let parser = CommitmentParser(calendar: utc)
        let daily = parser.parse("Write 500 words every day", today: day(2026, 12, 2))[0]
        #expect(Jump.checkInPreview(for: daily) == "Did you write 500 words today?")
        let once = parser.parse("Ask for one paid project by Friday", today: day(2026, 12, 2))[0]
        #expect(Jump.checkInPreview(for: once) == "Did you ask for one paid project?")
    }
}
