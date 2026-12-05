import Core
import Foundation
import Testing

@Suite("Path map")
struct PathTests {
    private func investorPath() -> PathMap {
        PathMap(
            destination: "Angel investor",
            startingPoint: "PM with $40k saved",
            jumps: [
                .init(title: "Learn how angel deals work", firstStep: "Read 3 term sheets by Friday"),
                .init(title: "Join a syndicate", firstStep: "Apply to 2 syndicates"),
                .init(title: "First $5k check"),
            ],
            createdAt: at(2026, 12, 2)
        )
    }

    @Test("Saving a path makes the current jump's first step a commitment")
    func followsCurrent() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let jump = try #require(state.path?.current)
        let id = try #require(jump.commitmentID)
        #expect(state.commitment(id)?.title == "Read 3 term sheets")
        #expect(state.commitment(id)?.notes == "Path: Learn how angel deals work")
    }

    @Test("Editing the current jump's first step updates its commitment instead of keeping the old one")
    func editedFirstStep() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        var path = try #require(state.path)
        let id = try #require(path.current?.commitmentID)
        path.jumps[0].firstStep = "Read 5 term sheets by Sunday"
        PathPlanner.set(path, in: &state, at: at(2026, 12, 3), calendar: utc)
        #expect(state.path?.current?.commitmentID == id)
        #expect(state.commitment(id)?.title == "Read 5 term sheets")
        #expect(state.commitment(id)?.schedule == .once(due: day(2026, 12, 6)))
        #expect(state.commitments.count == 1)
    }

    @Test("Changing only the first step's date or time updates its check-in")
    func scheduleOnlyEdit() throws {
        var state = started()
        var path = investorPath()
        path.jumps[0].firstStep = "Submit application tomorrow at 9am"
        PathPlanner.set(path, in: &state, at: at(2026, 12, 2), calendar: utc)
        let id = try #require(state.path?.current?.commitmentID)
        var edited = try #require(state.path)
        edited.jumps[0].firstStep = "Submit application in 3 days at 5pm"
        PathPlanner.set(edited, in: &state, at: at(2026, 12, 2), calendar: utc)
        #expect(state.commitment(id)?.schedule == .once(due: day(2026, 12, 5)))
        #expect(state.commitment(id)?.checkInTime == TimeOfDay(hour: 17))
    }

    @Test("Blank jumps are dropped and the path is capped")
    func cleans() {
        var path = investorPath()
        path.jumps.append(.init(title: "   "))
        path.jumps += (0 ..< 10).map { .init(title: "Jump \($0)") }
        var state = started()
        PathPlanner.set(path, in: &state, at: at(2026, 12, 2), calendar: utc)
        #expect(state.path?.jumps.count == PathMap.maxJumps)
        #expect(state.path?.jumps.contains { $0.title.trimmingCharacters(in: .whitespaces).isEmpty } == false)
    }

    @Test("Completing a jump finishes its commitment and follows the next")
    func completes() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let first = try #require(state.path?.current)
        PathPlanner.complete(first.id, in: &state, at: at(2026, 12, 5), calendar: utc)
        #expect(try state.commitment(#require(first.commitmentID))?.status == .done)
        #expect(state.path?.current?.title == "Join a syndicate")
        #expect(state.path?.current?.commitmentID != nil)
        #expect(state.path?.doneCount == 1)
        #expect(state.thread.last?.text.contains("Next up: Join a syndicate") == true)
    }

    @Test("Reopening a jump brings back its commitment and withdraws the unanswered next step")
    func reopens() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let first = try #require(state.path?.current)
        let firstCommitment = try #require(first.commitmentID)
        PathPlanner.complete(first.id, in: &state, at: at(2026, 12, 5), calendar: utc)
        let nextCommitment = try #require(state.path?.current?.commitmentID)
        PathPlanner.reopen(first.id, in: &state, at: at(2026, 12, 5), calendar: utc)
        #expect(state.path?.current?.id == first.id)
        #expect(state.commitment(firstCommitment)?.status == .active)
        #expect(state.commitment(firstCommitment)?.history.isEmpty == true)
        #expect(state.commitment(nextCommitment) == nil)
        #expect(state.path?.jumps[1].commitmentID == nil)
        #expect(state.active.count == 1)
        #expect(!state.thread.contains { $0.text.hasPrefix("Jump done") })
        // Doing it again says it once and doesn't duplicate the next step.
        PathPlanner.complete(first.id, in: &state, at: at(2026, 12, 5, 10), calendar: utc)
        #expect(state.thread.count { $0.text.hasPrefix("Jump done") } == 1)
        #expect(state.active.count == 1)
    }

    @Test("A jump whose first step you already follow links to it instead of copying it")
    func linksExistingCommitment() throws {
        var state = started()
        let existing = Commitment(title: "Read 3 term sheets", schedule: .once(due: nil), createdAt: at(2026, 12, 1))
        state.commitments.append(existing)
        let before = state.commitments.count
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        #expect(state.path?.current?.commitmentID == existing.id)
        #expect(state.commitments.count == before)
        // Mapping the path again lets go of the borrowed commitment; it stays the user's own.
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 3), calendar: utc)
        #expect(state.commitment(existing.id)?.status == .active)
        // Rewording the step follows a new commitment and leaves the borrowed one alone.
        var path = try #require(state.path)
        path.jumps[0].firstStep = "Read 5 term sheets"
        PathPlanner.set(path, in: &state, at: at(2026, 12, 3), calendar: utc)
        #expect(state.commitment(existing.id)?.title == "Read 3 term sheets")
        #expect(state.commitment(existing.id)?.status == .active)
        #expect(state.path?.current?.commitmentID != existing.id)
    }

    @Test("Making a jump retires its open check-in cards; reopening restores them")
    func completeRetiresCards() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let step = try #require(state.path?.current)
        let id = try #require(step.commitmentID)
        let asked = DayKey(year: 2026, month: 12, day: 4)
        state.thread.append(ThreadMessage(
            at: at(2026, 12, 4),
            author: .coach,
            text: "Did you do it?",
            kind: .checkIn(commitmentID: id, day: asked, answer: nil)
        ))
        let card = state.thread.count - 1
        PathPlanner.complete(step.id, in: &state, at: at(2026, 12, 5), calendar: utc)
        #expect(state.thread[card].kind == .checkIn(commitmentID: id, day: asked, answer: .done))
        PathPlanner.reopen(step.id, in: &state, at: at(2026, 12, 5), calendar: utc)
        #expect(state.thread[card].kind == .checkIn(commitmentID: id, day: asked, answer: nil))
    }

    @Test("Reopening a jump keeps a first step the user finished on their own")
    func reopenKeepsOwnDone() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let first = try #require(state.path?.current)
        let id = try #require(first.commitmentID)
        Agenda.record(.done, for: id, on: DayKey(year: 2026, month: 12, day: 5), at: at(2026, 12, 5), in: &state)
        state.update(id) { $0.status = .done }
        PathPlanner.complete(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        PathPlanner.reopen(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        #expect(state.commitment(id)?.status == .done)
        #expect(state.commitment(id)?.history.count == 1)
    }

    @Test("Reopening a jump brings back the answer it replaced")
    func reopenRestoresDisplacedAnswer() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let first = try #require(state.path?.current)
        let id = try #require(first.commitmentID)
        let day = DayKey(year: 2026, month: 12, day: 5)
        Agenda.record(.notToday, note: "Too tired", for: id, on: day, at: at(2026, 12, 5), in: &state)
        PathPlanner.complete(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        PathPlanner.reopen(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        #expect(state.commitment(id)?.status == .active)
        #expect(state.commitment(id)?.history.map(\.outcome) == [.notToday])
        #expect(state.commitment(id)?.history.first?.note == "Too tired")
    }

    @Test("Making a jump updates a same-day Tomorrow card; reopening puts it back")
    func completeUpdatesAnsweredCard() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let first = try #require(state.path?.current)
        let id = try #require(first.commitmentID)
        let today = DayKey(year: 2026, month: 12, day: 5)
        state.thread.append(ThreadMessage(
            at: at(2026, 12, 5),
            author: .coach,
            text: "Did you do it?",
            kind: .checkIn(commitmentID: id, day: today, answer: nil)
        ))
        let card = state.thread.count - 1
        CoachEngine.answer(.notToday, commitmentID: id, day: today, in: &state, at: at(2026, 12, 5, 10), calendar: utc)
        PathPlanner.complete(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        #expect(state.thread[card].kind == .checkIn(commitmentID: id, day: today, answer: .done))
        PathPlanner.reopen(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        #expect(state.thread[card].kind == .checkIn(commitmentID: id, day: today, answer: .notToday))
    }

    @Test("Renaming a jump keeps its finished first step")
    func renameKeepsDoneStep() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let id = try #require(state.path?.current?.commitmentID)
        let count = state.commitments.count
        Agenda.record(.done, for: id, on: DayKey(year: 2026, month: 12, day: 3), at: at(2026, 12, 3), in: &state)
        state.update(id) { $0.status = .done }
        var renamed = try #require(state.path)
        renamed.jumps[0].title += " (renamed)"
        PathPlanner.set(renamed, in: &state, at: at(2026, 12, 4), calendar: utc)
        #expect(state.commitments.count == count)
        #expect(state.path?.current?.commitmentID == id)
    }

    @Test("Mapping the path again withdraws the old current step")
    func remapWithdraws() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let old = try #require(state.path?.current?.commitmentID)
        var remapped = investorPath()
        remapped.jumps = [.init(title: "Write about angel deals", firstStep: "Publish one post by Sunday")]
        PathPlanner.set(remapped, in: &state, at: at(2026, 12, 3), calendar: utc)
        #expect(state.commitment(old) == nil)
        #expect(state.active.count == 1)
        #expect(state.active.first?.id == state.path?.current?.commitmentID)
    }

    @Test("Mapping again drops an answered step and retires its open card")
    func remapRetiresCards() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let old = try #require(state.path?.current?.commitmentID)
        Agenda.record(.notToday, for: old, on: DayKey(year: 2026, month: 12, day: 2), at: at(2026, 12, 2), in: &state)
        let asked = DayKey(year: 2026, month: 12, day: 3)
        state.thread.append(ThreadMessage(
            at: at(2026, 12, 3),
            author: .coach,
            text: "Did you do it?",
            kind: .checkIn(commitmentID: old, day: asked, answer: nil)
        ))
        let card = state.thread.count - 1
        var remapped = investorPath()
        remapped.jumps = [.init(title: "Write about angel deals", firstStep: "Publish one post by Sunday")]
        PathPlanner.set(remapped, in: &state, at: at(2026, 12, 3), calendar: utc)
        #expect(state.commitment(old)?.status == .dropped)
        #expect(state.thread[card].kind == .checkIn(commitmentID: old, day: asked, answer: .dropped))
    }

    @Test("Saving an unchanged path keeps a finished first step finished")
    func unchangedSaveKeepsDoneStep() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let id = try #require(state.path?.current?.commitmentID)
        let count = state.commitments.count
        Agenda.record(.done, for: id, on: DayKey(year: 2026, month: 12, day: 3), at: at(2026, 12, 3), in: &state)
        state.update(id) { $0.status = .done }
        let saved = try #require(state.path)
        PathPlanner.set(saved, in: &state, at: at(2026, 12, 4), calendar: utc)
        #expect(state.commitments.count == count)
        #expect(state.path?.current?.commitmentID == id)
        #expect(state.commitment(id)?.status == .done)
    }

    @Test("A jump with no first step and no date gets a one-week check-in")
    func defaultDue() throws {
        var state = started()
        var path = investorPath()
        path.jumps = [.init(title: "First $5k check")]
        PathPlanner.set(path, in: &state, at: at(2026, 12, 2), calendar: utc)
        let id = try #require(state.path?.current?.commitmentID)
        #expect(state.commitment(id)?.schedule == .once(due: day(2026, 12, 9)))
    }

    @Test("Finishing the last jump completes the path")
    func lastJump() throws {
        var state = started()
        var path = investorPath()
        path.jumps = [.init(title: "Only jump")]
        PathPlanner.set(path, in: &state, at: at(2026, 12, 2), calendar: utc)
        try PathPlanner.complete(#require(state.path?.current?.id), in: &state, at: at(2026, 12, 3), calendar: utc)
        #expect(state.path?.isComplete == true)
        #expect(state.path?.progress == 1)
    }

    @Test("Old saved state without a path still decodes")
    func decodesWithoutPath() throws {
        let data = try JSONEncoder().encode(started())
        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "path")
        let decoded = try JSONDecoder().decode(LifeState.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.path == nil)
    }

    @Test("Remapping keeps earlier days' pies: a withdrawn step still counted as open then")
    func remapKeepsPastPies() {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        if let step = state.path?.current?.commitmentID {
            state.update(step) { $0.schedule = .once(due: nil) }
        }
        let kept = Commitment(title: "Write", createdAt: at(2026, 12, 2))
        state.commitments.append(kept)
        Agenda.record(.done, for: kept.id, on: day(2026, 12, 3), at: at(2026, 12, 3, 19), in: &state)
        let before = TwoFutures.on(day(2026, 12, 3), in: state, calendar: utc)
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 4), calendar: utc)
        #expect(TwoFutures.on(day(2026, 12, 3), in: state, calendar: utc) == before)
    }

    @Test("Rescheduling a step that already came due keeps earlier days' pies")
    func rescheduleKeepsPastPies() throws {
        var state = started()
        var path = investorPath()
        path.jumps[0].firstStep = "Submit application today at 6pm"
        PathPlanner.set(path, in: &state, at: at(2026, 12, 1, 9), calendar: utc)
        let first = try #require(state.path?.current?.commitmentID)
        let before = TwoFutures.on(day(2026, 12, 1), in: state, calendar: utc)
        #expect(before.open == 1)
        var edited = try #require(state.path)
        edited.jumps[0].firstStep = "Submit application in 3 days at 6pm"
        PathPlanner.set(edited, in: &state, at: at(2026, 12, 2, 9), calendar: utc)
        #expect(TwoFutures.on(day(2026, 12, 1), in: state, calendar: utc) == before)
        let next = try #require(state.path?.current?.commitmentID)
        #expect(next != first)
        #expect(state.commitment(next)?.status == .active)
        #expect(state.commitment(first)?.status == .dropped)
    }

    @Test("Reopening a jump keeps a first step the user finished on their own")
    func reopenKeepsOwnDone() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let first = try #require(state.path?.current)
        let id = try #require(first.commitmentID)
        Agenda.record(.done, for: id, on: DayKey(year: 2026, month: 12, day: 5), at: at(2026, 12, 5), in: &state)
        state.update(id) { $0.status = .done }
        PathPlanner.complete(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        PathPlanner.reopen(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        #expect(state.commitment(id)?.status == .done)
        #expect(state.commitment(id)?.history.count == 1)
    }

    @Test("Reopening a jump brings back the answer it replaced")
    func reopenRestoresDisplacedAnswer() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let first = try #require(state.path?.current)
        let id = try #require(first.commitmentID)
        let day = DayKey(year: 2026, month: 12, day: 5)
        Agenda.record(.notToday, note: "Too tired", for: id, on: day, at: at(2026, 12, 5), in: &state)
        PathPlanner.complete(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        PathPlanner.reopen(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        #expect(state.commitment(id)?.status == .active)
        #expect(state.commitment(id)?.history.map(\.outcome) == [.notToday])
        #expect(state.commitment(id)?.history.first?.note == "Too tired")
    }

    @Test("Making a jump updates a same-day Tomorrow card; reopening puts it back")
    func completeUpdatesAnsweredCard() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let first = try #require(state.path?.current)
        let id = try #require(first.commitmentID)
        let today = DayKey(year: 2026, month: 12, day: 5)
        state.thread.append(ThreadMessage(
            at: at(2026, 12, 5),
            author: .coach,
            text: "Did you do it?",
            kind: .checkIn(commitmentID: id, day: today, answer: nil)
        ))
        let card = state.thread.count - 1
        CoachEngine.answer(.notToday, commitmentID: id, day: today, in: &state, at: at(2026, 12, 5, 10), calendar: utc)
        PathPlanner.complete(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        #expect(state.thread[card].kind == .checkIn(commitmentID: id, day: today, answer: .done))
        PathPlanner.reopen(first.id, in: &state, at: at(2026, 12, 5, 18), calendar: utc)
        #expect(state.thread[card].kind == .checkIn(commitmentID: id, day: today, answer: .notToday))
    }

    @Test("Renaming a jump keeps its finished first step")
    func renameKeepsDoneStep() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let id = try #require(state.path?.current?.commitmentID)
        let count = state.commitments.count
        Agenda.record(.done, for: id, on: DayKey(year: 2026, month: 12, day: 3), at: at(2026, 12, 3), in: &state)
        state.update(id) { $0.status = .done }
        var renamed = try #require(state.path)
        renamed.jumps[0].title += " (renamed)"
        PathPlanner.set(renamed, in: &state, at: at(2026, 12, 4), calendar: utc)
        #expect(state.commitments.count == count)
        #expect(state.path?.current?.commitmentID == id)
    }

    @Test("Mapping the path again withdraws the old current step")
    func remapWithdraws() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let old = try #require(state.path?.current?.commitmentID)
        var remapped = investorPath()
        remapped.jumps = [.init(title: "Write about angel deals", firstStep: "Publish one post by Sunday")]
        PathPlanner.set(remapped, in: &state, at: at(2026, 12, 3), calendar: utc)
        #expect(state.commitment(old) == nil)
        #expect(state.active.count == 1)
        #expect(state.active.first?.id == state.path?.current?.commitmentID)
    }

    @Test("Mapping again drops an answered step and retires its open card")
    func remapRetiresCards() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let old = try #require(state.path?.current?.commitmentID)
        Agenda.record(.notToday, for: old, on: DayKey(year: 2026, month: 12, day: 2), at: at(2026, 12, 2), in: &state)
        let asked = DayKey(year: 2026, month: 12, day: 3)
        state.thread.append(ThreadMessage(
            at: at(2026, 12, 3),
            author: .coach,
            text: "Did you do it?",
            kind: .checkIn(commitmentID: old, day: asked, answer: nil)
        ))
        let card = state.thread.count - 1
        var remapped = investorPath()
        remapped.jumps = [.init(title: "Write about angel deals", firstStep: "Publish one post by Sunday")]
        PathPlanner.set(remapped, in: &state, at: at(2026, 12, 3), calendar: utc)
        #expect(state.commitment(old)?.status == .dropped)
        #expect(state.thread[card].kind == .checkIn(commitmentID: old, day: asked, answer: .dropped))
    }

    @Test("Saving an unchanged path keeps a finished first step finished")
    func unchangedSaveKeepsDoneStep() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let id = try #require(state.path?.current?.commitmentID)
        let count = state.commitments.count
        Agenda.record(.done, for: id, on: DayKey(year: 2026, month: 12, day: 3), at: at(2026, 12, 3), in: &state)
        state.update(id) { $0.status = .done }
        let saved = try #require(state.path)
        PathPlanner.set(saved, in: &state, at: at(2026, 12, 4), calendar: utc)
        #expect(state.commitments.count == count)
        #expect(state.path?.current?.commitmentID == id)
        #expect(state.commitment(id)?.status == .done)
    }

    @Test("A jump with no first step and no date gets a one-week check-in")
    func defaultDue() throws {
        var state = started()
        var path = investorPath()
        path.jumps = [.init(title: "First $5k check")]
        PathPlanner.set(path, in: &state, at: at(2026, 12, 2), calendar: utc)
        let id = try #require(state.path?.current?.commitmentID)
        #expect(state.commitment(id)?.schedule == .once(due: day(2026, 12, 9)))
    }

    @Test("Finishing the last jump completes the path")
    func lastJump() throws {
        var state = started()
        var path = investorPath()
        path.jumps = [.init(title: "Only jump")]
        PathPlanner.set(path, in: &state, at: at(2026, 12, 2), calendar: utc)
        try PathPlanner.complete(#require(state.path?.current?.id), in: &state, at: at(2026, 12, 3), calendar: utc)
        #expect(state.path?.isComplete == true)
        #expect(state.path?.progress == 1)
    }

    @Test("Old saved state without a path still decodes")
    func decodesWithoutPath() throws {
        let data = try JSONEncoder().encode(started())
        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "path")
        let decoded = try JSONDecoder().decode(LifeState.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.path == nil)
    }

    @Test("Remapping keeps earlier days' pies: a withdrawn step still counted as open then")
    func remapKeepsPastPies() {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        if let step = state.path?.current?.commitmentID {
            state.update(step) { $0.schedule = .once(due: nil) }
        }
        let kept = Commitment(title: "Write", createdAt: at(2026, 12, 2))
        state.commitments.append(kept)
        Agenda.record(.done, for: kept.id, on: day(2026, 12, 3), at: at(2026, 12, 3, 19), in: &state)
        let before = TwoFutures.on(day(2026, 12, 3), in: state, calendar: utc)
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 4), calendar: utc)
        #expect(TwoFutures.on(day(2026, 12, 3), in: state, calendar: utc) == before)
    }

    @Test("Rescheduling a step that already came due keeps earlier days' pies")
    func rescheduleKeepsPastPies() throws {
        var state = started()
        var path = investorPath()
        let current = try #require(path.current)
        let index = try #require(path.jumps.firstIndex { $0.id == current.id })
        path.jumps[index].action = "Submit application today at 6pm"
        PathPlanner.set(path, in: &state, at: at(2026, 12, 1, 9), calendar: utc)
        let before = TwoFutures.on(day(2026, 12, 1), in: state, calendar: utc)
        #expect(before.open == 1)
        path.jumps[index].action = "Submit application in 3 days at 6pm"
        PathPlanner.set(path, in: &state, at: at(2026, 12, 2, 9), calendar: utc)
        #expect(TwoFutures.on(day(2026, 12, 1), in: state, calendar: utc) == before)
        let step = try #require(state.path?.current?.commitmentID).flatMap { state.commitment($0) }
        #expect(step?.status == .active)
        #expect(step?.title == "Submit application")
    }

    @Test("Reopening a jump keeps earlier days' pies when the next step was already open then")
    func reopenKeepsPastPies() throws {
        var state = started()
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        let first = try #require(state.path?.current)
        PathPlanner.complete(first.id, in: &state, at: at(2026, 12, 2, 10), calendar: utc)
        let next = try #require(state.path?.current?.commitmentID)
        state.update(next) { $0.schedule = .once(due: nil) }
        let before = TwoFutures.on(day(2026, 12, 3), in: state, calendar: utc)
        PathPlanner.reopen(first.id, in: &state, at: at(2026, 12, 4), calendar: utc)
        #expect(TwoFutures.on(day(2026, 12, 3), in: state, calendar: utc) == before)
        #expect(state.commitment(next)?.status == .dropped)
    }

    @Test("Saving the path unchanged leaves a borrowed habit's schedule alone")
    func borrowedKeepsSchedule() throws {
        var state = started()
        var habit = Commitment(title: "Read 3 Term Sheets", schedule: .daily, createdAt: at(2026, 12, 1))
        habit.checkInTime = TimeOfDay(hour: 21)
        state.commitments.append(habit)
        PathPlanner.set(investorPath(), in: &state, at: at(2026, 12, 2), calendar: utc)
        #expect(state.path?.current?.commitmentID == habit.id)
        try PathPlanner.set(#require(state.path), in: &state, at: at(2026, 12, 3), calendar: utc)
        #expect(state.commitment(habit.id)?.schedule == .daily)
        #expect(state.commitment(habit.id)?.checkInTime == TimeOfDay(hour: 21))
        #expect(state.commitment(habit.id)?.title == "Read 3 Term Sheets")
    }
}
