import Core
import Foundation
import Testing

@Suite("Coach")
struct CoachTests {
    @Test("Nothing happens before onboarding")
    func notStarted() {
        var state = LifeState()
        CoachEngine.refresh(&state, at: at(2026, 12, 2), calendar: utc)
        #expect(state.thread.isEmpty)
    }

    @Test("Morning briefing once per day, then check-ins as their times pass")
    func dayFlow() {
        let write = Commitment(title: "Write 500 words", schedule: .daily, checkInTime: TimeOfDay(hour: 9), createdAt: at(2026, 12, 2, 7))
        let apply = Commitment(title: "Apply to Stripe", checkInTime: TimeOfDay(hour: 18), createdAt: at(2026, 12, 2, 7))
        var state = started([write, apply])

        CoachEngine.refresh(&state, at: at(2026, 12, 2, 8), calendar: utc)
        #expect(state.thread.count == 1)
        #expect(state.thread[0].text.hasPrefix("Morning. 2 things today"))

        CoachEngine.refresh(&state, at: at(2026, 12, 2, 9, 5), calendar: utc)
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 9, 30), calendar: utc) // idempotent
        #expect(state.thread.count == 2)
        #expect(state.thread[1].kind == .checkIn(commitmentID: write.id, day: day(2026, 12, 2), answer: nil))
        #expect(state.thread[1].text == "Did you write 500 words today?")
    }

    @Test("Answering marks the bubble, records the outcome and replies")
    func answering() {
        let write = Commitment(title: "Write", schedule: .daily, checkInTime: TimeOfDay(hour: 9), createdAt: at(2026, 12, 1))
        var state = started([write])
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 10), calendar: utc)
        CoachEngine.answer(.done, commitmentID: write.id, day: day(2026, 12, 2), in: &state, at: at(2026, 12, 2, 10), calendar: utc)
        #expect(state.thread.contains { $0.kind == .checkIn(commitmentID: write.id, day: day(2026, 12, 2), answer: .done) })
        #expect(state.thread.last?.author == .coach)
        #expect(state.commitment(write.id)?.checkIn(on: day(2026, 12, 2))?.outcome == .done)
    }

    @Test("'Tomorrow' asks why, and the next message is saved as the reason")
    func reason() {
        let write = Commitment(title: "Write", schedule: .daily, createdAt: at(2026, 12, 1))
        var state = started([write])
        CoachEngine.answer(.notToday, commitmentID: write.id, day: day(2026, 12, 2), in: &state, at: at(2026, 12, 2, 19), calendar: utc)
        #expect(state.coach.awaitingReasonFor == write.id)
        let drafts = CoachEngine.userSaid("phone first thing", in: &state, at: at(2026, 12, 2, 19, 1), calendar: utc)
        #expect(drafts.isEmpty)
        #expect(state.commitment(write.id)?.history.last?.note == "phone first thing")
        #expect(state.coach.awaitingReasonFor == nil)
    }

    @Test("Capture adds commitments with a confirmation and supports undo")
    func capture() {
        var state = started()
        let drafts = CoachEngine.userSaid("apply to stripe by friday", in: &state, at: at(2026, 12, 2), calendar: utc)
        CoachEngine.add(drafts, in: &state, at: at(2026, 12, 2))
        #expect(state.commitments.count == 1)
        guard let added = state.thread.last, case .added(let ids, false) = added.kind else {
            Issue.record("expected an added card")
            return
        }
        #expect(ids == state.commitments.map(\.id))
        CoachEngine.undoAdded(messageID: added.id, in: &state)
        #expect(state.commitments.isEmpty)
    }

    @Test("After 3 misses the check-in itself is the nudge: one message, asked once")
    func nudge() {
        var write = Commitment(title: "Write", schedule: .daily, checkInTime: TimeOfDay(hour: 9), createdAt: at(2026, 11, 28))
        write.history = [CheckIn(day: day(2026, 11, 28), outcome: .done, at: at(2026, 11, 28))]
        var state = started([write])
        state.direction.antiVision = "Scrolling through the best hours of my life.\nMore text."
        state.coach.lastBriefing = day(2026, 12, 2)
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 10), calendar: utc)
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 11), calendar: utc)
        // No separate nudge bubble repeating the question.
        #expect(!state.thread.contains {
            if case .nudge = $0.kind {
                true
            } else {
                false
            }
        })
        let about = state.thread.filter { $0.kind == .checkIn(commitmentID: write.id, day: day(2026, 12, 2), answer: nil) }
        #expect(about.count == 1)
        #expect(about.first?.text == "\"Write\" slipped 3 days. What's in the way?")
        #expect(state.coach.nudges.contains("\(write.id)|\(day(2026, 12, 2).id)"))
    }

    @Test("Evening review posts a Two Futures card once")
    func futuresCard() {
        let write = Commitment(title: "Write", schedule: .daily, checkInTime: TimeOfDay(hour: 9), createdAt: at(2026, 12, 1))
        var state = started([write])
        CoachEngine.answer(.done, commitmentID: write.id, day: day(2026, 12, 2), in: &state, at: at(2026, 12, 2, 10), calendar: utc)
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 21), calendar: utc)
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 22), calendar: utc)
        let cards = state.thread.filter { $0.kind == .futures(day: day(2026, 12, 2)) }
        #expect(cards.count == 1)
        #expect(cards[0].text == "A vote for the life you want: 1 to 0.")
    }

    @Test("Two Futures needle")
    func needle() {
        #expect(TwoFutures(day: day(2026, 12, 2), forVision: 3, forAntiVision: 1, open: 0).needle == 0.75)
        #expect(TwoFutures(day: day(2026, 12, 2), forVision: 0, forAntiVision: 0, open: 2).needle == 0.5)
    }
}

@Suite("Reset day")
struct ResetTests {
    @Test("Morning has 5 anti-vision, 5 vision and 1 identity prompt with unique IDs")
    func prompts() {
        let sections = Prompts.morning.map(\.section)
        #expect(sections.filter { $0 == .antiVision }.count == 5)
        #expect(sections.filter { $0 == .vision }.count == 5)
        #expect(sections.last == .identity)
        let ids = (Prompts.morning + Prompts.interrupts).map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test("Plan lists what's missing")
    func planValidation() {
        #expect(PlanDraft().missing.count == 4)
        let ready = PlanDraft(
            identity: "I am a writer",
            yearGoal: "Go independent",
            monthFocus: "4 essays",
            commitments: ["write daily", ""]
        )
        #expect(ready.isReady)
    }

    @Test("Finishing writes direction, creates commitments and starts the coach")
    func finish() {
        var state = LifeState()
        var session = ResetSession(startedAt: at(2026, 12, 2, 7))
        session.answers = ["av1": "Stuck at the same desk", "v1": "Writing for a living"]
        session.plan = PlanDraft(
            identity: "I am a writer who ships", yearGoal: "Go independent", monthFocus: "Publish 4 essays",
            commitments: ["Write 500 words every day at 9am", "Apply to Stripe by Friday"]
        )
        state.reset = session
        #expect(ResetFlow.finish(&state, at: at(2026, 12, 2, 20), calendar: utc))
        #expect(state.hasStarted)
        #expect(state.direction.identity == "I am a writer who ships")
        #expect(state.direction.antiVision == "Stuck at the same desk")
        #expect(state.commitments.map(\.title) == ["Write 500 words", "Apply to Stripe"])
        #expect(state.commitments[0].schedule == .daily)
        #expect(state.reset?.phase == .done)
        #expect(state.thread.first?.text.hasPrefix("Done. I'll check in on these:") == true)
    }

    @Test("An unready plan doesn't finish")
    func unready() {
        var state = LifeState(reset: ResetSession(startedAt: at(2026, 12, 2)))
        #expect(!ResetFlow.finish(&state, at: at(2026, 12, 2), calendar: utc))
        #expect(!state.hasStarted)
    }

    @Test("Headline takes the first line and trims long text at a word")
    func headline() {
        #expect(ResetSession.headline("First line\nSecond") == "First line")
        #expect(ResetSession.headline("one two three four", maxLength: 10) == "one two…")
    }
}

@Suite("Notifications plan")
struct NotificationPlanTests {
    @Test("Interrupt times spread across the window")
    func interrupts() {
        let times = NotificationPlanner.interruptTimes(count: 4, start: at(2026, 12, 2, 9), end: at(2026, 12, 2, 17))
        #expect(times.count == 4)
        #expect(times == times.sorted())
        #expect(times.allSatisfy { $0 > at(2026, 12, 2, 9) && $0 < at(2026, 12, 2, 17) })
        #expect(NotificationPlanner.interruptTimes(count: 0, start: at(2026, 12, 2, 9), end: at(2026, 12, 2, 17)).isEmpty)
    }

    @Test("Check-ins only for future, unanswered items; bodies never contain user notes")
    func checkIns() {
        var write = Commitment(title: "Write", schedule: .daily, checkInTime: TimeOfDay(hour: 9), createdAt: at(2026, 12, 1))
        write.history = [CheckIn(day: day(2026, 12, 2), outcome: .notToday, note: "SECRET", at: at(2026, 12, 2, 9))]
        let state = started([write])
        let plan = NotificationPlanner.plan(for: state, from: at(2026, 12, 2, 12), days: 2, calendar: utc)
        let checkIns = plan.filter { $0.category == .checkIn }
        #expect(checkIns.map(\.id) == ["check-\(write.id)-2026-12-03"])
        #expect(!plan.contains { $0.body.contains("SECRET") })
        #expect(plan.count <= NotificationPlanner.limit)
    }

    @Test("During reset day only interrupts are planned")
    func resetDay() {
        var reset = ResetSession(startedAt: at(2026, 12, 2, 7), phase: .day)
        reset.interruptTimes = NotificationPlanner.interruptTimes(count: 4, start: at(2026, 12, 2, 9), end: at(2026, 12, 2, 17))
        reset.interruptAnswers = ["in1": "answered"]
        let state = LifeState(reset: reset)
        let plan = NotificationPlanner.plan(for: state, from: at(2026, 12, 2, 8), calendar: utc)
        #expect(plan.map(\.reference) == ["in2", "in3", "in4"])
        #expect(plan.allSatisfy { $0.category == .interrupt })
    }

    @Test("A Tomorrow still counts against the day after the commitment is finished")
    func finishedCommitmentKeepsItsMisses() {
        let commitment = Commitment(
            title: "Apply", schedule: .daily, status: .done, createdAt: at(2026, 11, 30),
            history: [CheckIn(day: day(2026, 12, 1), outcome: .notToday, at: at(2026, 12, 1, 20))]
        )
        let futures = TwoFutures.on(day(2026, 12, 1), in: started([commitment]), calendar: utc)
        #expect(futures.forAntiVision == 1)
    }

    @Test("Finishing a one-off retires its older cards and ignores late answers")
    func finishedOneOffRetiresCards() {
        let commitment = Commitment(title: "Apply", schedule: .once(due: day(2026, 12, 1)), createdAt: at(2026, 11, 30))
        var state = started([commitment])
        for asked in [day(2026, 12, 1), day(2026, 12, 2)] {
            state.thread.append(ThreadMessage(
                at: at(2026, 12, 2), author: .coach, text: "Did you apply?",
                kind: .checkIn(commitmentID: commitment.id, day: asked, answer: nil)
            ))
        }
        CoachEngine.answer(.done, commitmentID: commitment.id, day: day(2026, 12, 2), in: &state, at: at(2026, 12, 2, 19), calendar: utc)
        CoachEngine.answer(.dropped, commitmentID: commitment.id, day: day(2026, 12, 1), in: &state, at: at(2026, 12, 2, 19), calendar: utc)
        let open = state.thread.filter {
            if case .checkIn(_, _, .none) = $0.kind {
                return true
            }
            return false
        }
        #expect(open.isEmpty)
        #expect(state.commitment(commitment.id)?.status == .done)
        #expect(state.commitment(commitment.id)?.history.count == 1)
    }

    @Test("Revising Tomorrow to Done updates that day's card")
    func revisedAnswerUpdatesCard() {
        let commitment = Commitment(title: "Write", schedule: .daily, createdAt: at(2026, 11, 30))
        var state = started([commitment])
        state.thread.append(ThreadMessage(
            at: at(2026, 12, 2), author: .coach, text: "Did you write?",
            kind: .checkIn(commitmentID: commitment.id, day: day(2026, 12, 2), answer: nil)
        ))
        CoachEngine.answer(
            .notToday,
            commitmentID: commitment.id,
            day: day(2026, 12, 2),
            in: &state,
            at: at(2026, 12, 2, 19),
            calendar: utc
        )
        CoachEngine.answer(.done, commitmentID: commitment.id, day: day(2026, 12, 2), in: &state, at: at(2026, 12, 2, 21), calendar: utc)
        let answers: [Outcome?] = state.thread.compactMap {
            if case let .checkIn(_, _, answer) = $0.kind {
                return answer
            }
            return nil
        }
        #expect(answers == [.done])
    }

    @Test("The evening review still posts when every one-off was finished today")
    func reviewAfterFinishingEverything() {
        let commitment = Commitment(title: "Apply", schedule: .once(due: day(2026, 12, 2)), createdAt: at(2026, 12, 1))
        var state = started([commitment])
        CoachEngine.answer(.done, commitmentID: commitment.id, day: day(2026, 12, 2), in: &state, at: at(2026, 12, 2, 12), calendar: utc)
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 23), calendar: utc)
        #expect(state.thread.contains {
            if case .futures = $0.kind {
                return true
            }
            return false
        })
    }

    @Test("A late Tomorrow on an off-schedule day still counts that day")
    func offScheduleVoteCounts() {
        // Weekly on Fridays (weekday 6); answered Tomorrow on Sunday, December 6.
        let commitment = Commitment(
            title: "Review the week", schedule: .weekly([6]), createdAt: at(2026, 11, 30),
            history: [CheckIn(day: day(2026, 12, 6), outcome: .notToday, at: at(2026, 12, 6, 10))]
        )
        let futures = TwoFutures.on(day(2026, 12, 6), in: started([commitment]), calendar: utc)
        #expect(futures.forAntiVision == 1)
    }

    @Test("A reason question for a step that got finished doesn't swallow the next message")
    func staleReasonIsIgnored() {
        let commitment = Commitment(title: "Email Dana", schedule: .once(due: nil), createdAt: at(2026, 12, 1))
        var state = started([commitment])
        CoachEngine.answer(
            .notToday,
            commitmentID: commitment.id,
            day: day(2026, 12, 2),
            in: &state,
            at: at(2026, 12, 2, 18),
            calendar: utc
        )
        #expect(state.pendingReasonFor == commitment.id)
        Agenda.record(.done, for: commitment.id, on: day(2026, 12, 2), at: at(2026, 12, 2, 19), in: &state)
        #expect(state.pendingReasonFor == nil)
        let drafts = CoachEngine.userSaid("Call mom tomorrow", in: &state, at: at(2026, 12, 2, 20), calendar: utc)
        #expect(drafts.map(\.title) == ["Call mom"])
        #expect(state.coach.awaitingReasonFor == nil)
    }

    @Test("A day's pie counts what's still open")
    func keptCountsOpen() {
        let futures = TwoFutures(day: day(2026, 12, 2), forVision: 1, forAntiVision: 0, open: 2)
        #expect(futures.kept == 1.0 / 3.0)
        #expect(TwoFutures(day: day(2026, 12, 2), forVision: 0, forAntiVision: 0, open: 0).kept == nil)
    }

    @Test("Tomorrow on an older card follows up the day after the tap")
    func lateTomorrowFromCard() {
        let commitment = Commitment(title: "Review the week", schedule: .weekly([6]), createdAt: at(2026, 11, 30))
        var state = started([commitment])
        state.thread.append(ThreadMessage(
            at: at(2026, 12, 4, 18), author: .coach, text: "Did you review the week?",
            kind: .checkIn(commitmentID: commitment.id, day: day(2026, 12, 4), answer: nil)
        ))
        CoachEngine.answer(
            .notToday,
            commitmentID: commitment.id,
            day: day(2026, 12, 4),
            in: &state,
            at: at(2026, 12, 6, 10),
            calendar: utc
        )
        #expect(state.commitment(commitment.id)?.checkIn(on: day(2026, 12, 6))?.outcome == .notToday)
        #expect(Agenda.items(for: day(2026, 12, 7), in: state, calendar: utc).map(\.id) == [commitment.id])
        let open = state.thread.filter {
            if case .checkIn(_, _, .none) = $0.kind {
                return true
            }
            return false
        }
        #expect(open.isEmpty)
    }

    @Test("Saying a to-do again doesn't add a second copy")
    func addSkipsRepeats() {
        var state = started([Commitment(title: "Apply to Stripe", createdAt: at(2026, 12, 1))])
        CoachEngine.add(
            [
                .init(title: "apply to Stripe", schedule: .once(due: nil), checkInTime: .evening),
                .init(title: "Call mom", schedule: .once(due: nil), checkInTime: .evening),
            ],
            in: &state, at: at(2026, 12, 2)
        )
        #expect(state.active.map(\.title).sorted() == ["Apply to Stripe", "Call mom"])
        CoachEngine.add([.init(title: "Call mom", schedule: .once(due: nil), checkInTime: .evening)], in: &state, at: at(2026, 12, 2))
        #expect(state.active.count == 2)
        #expect(state.thread.last?.text.hasPrefix("I'm already holding you to that") == true)
    }

    @Test("Undo takes back the check-ins already asked about what it removes")
    func undoRemovesCards() throws {
        var state = started()
        CoachEngine.add([.init(title: "Call mom", schedule: .once(due: nil), checkInTime: .evening)], in: &state, at: at(2026, 12, 2, 9))
        let added = try #require(state.thread.last)
        CoachEngine.refresh(&state, at: at(2026, 12, 2, 19), calendar: utc)
        #expect(state.thread.contains {
            if case .checkIn = $0.kind {
                true
            } else {
                false
            }
        })
        CoachEngine.undoAdded(messageID: added.id, in: &state)
        #expect(!state.thread.contains {
            if case .checkIn = $0.kind {
                true
            } else {
                false
            }
        })
        #expect(state.active.isEmpty)
    }

    @Test("Finishing something later doesn't change an earlier day's pie")
    func pastDayKeepsOpen() {
        let first = Commitment(title: "Apply", createdAt: at(2026, 11, 30))
        let second = Commitment(title: "Call", createdAt: at(2026, 11, 30))
        var state = started([first, second])
        Agenda.record(.done, for: first.id, on: day(2026, 11, 30), at: at(2026, 11, 30, 19), in: &state)
        #expect(TwoFutures.on(day(2026, 11, 30), in: state, calendar: utc).kept == 0.5)
        Agenda.record(.done, for: second.id, on: day(2026, 12, 1), at: at(2026, 12, 1, 19), in: &state)
        #expect(TwoFutures.on(day(2026, 11, 30), in: state, calendar: utc).kept == 0.5)
        #expect(TwoFutures.on(day(2026, 12, 1), in: state, calendar: utc).kept == 1)
    }

    @Test("Dropping through an older card doesn't rewrite the days in between")
    func lateDropKeepsOpenDays() {
        let habit = Commitment(title: "Write", schedule: .daily, createdAt: at(2026, 11, 30))
        var state = started([habit])
        #expect(TwoFutures.on(day(2026, 12, 3), in: state, calendar: utc).open == 1)
        // On Dec 4 the Dec 2 card is answered Drop: the answer lands on Dec 2, the habit ends Dec 4.
        Agenda.record(.dropped, for: habit.id, on: day(2026, 12, 2), at: at(2026, 12, 4, 9), in: &state)
        #expect(TwoFutures.on(day(2026, 12, 3), in: state, calendar: utc).open == 1)
        #expect(TwoFutures.on(day(2026, 12, 5), in: state, calendar: utc).open == 0)
    }

    @Test("Skipping the reset says hello once")
    func skipGreetsOnce() {
        var state = LifeState()
        ResetFlow.skip(&state, at: at(2026, 12, 5, 15), calendar: utc)
        CoachEngine.refresh(&state, at: at(2026, 12, 5, 15), calendar: utc)
        #expect(state.thread.count == 1)
    }
}
