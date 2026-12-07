import AgentKit
import Core
import Foundation
import LifeKit
import Persistence
import Testing

@MainActor
@Suite("Life store")
struct LifeStoreTests {
    private func makeStore(
        _ state: LifeState = LifeState(),
        model: any LanguageModelProvider = ScriptedLanguageModel(available: false),
        repository: InMemoryLifeRepository? = nil,
        now: Date = Date(timeIntervalSince1970: 1_796_300_000)
    ) async -> (LifeStore, InMemoryLifeRepository) {
        let repo = repository ?? InMemoryLifeRepository(state)
        let store = LifeStore(repository: repo, clock: FixedClock(now), notifications: NoNotifications(), model: model)
        await store.load()
        return (store, repo)
    }

    @Test("Loads into the ready state")
    func loads() async {
        let (store, _) = await makeStore()
        #expect(store.loadState == .ready)
    }

    @Test("Reset answers persist after flush (AC: nothing typed is lost)")
    func persistsAnswers() async throws {
        let (store, repo) = await makeStore()
        store.startReset()
        store.setAnswer("I scroll for hours", for: "av1")
        await store.flush()
        #expect(try await repo.load().reset?.answers["av1"] == "I scroll for hours")
    }

    @Test("The 60-second jump starts the coach; the full reset opens later from the coach")
    func jumpThenDeeper() async throws {
        let (store, repo) = await makeStore()
        #expect(!store.finishJump(autopilot: [], wants: [], firstMove: "", askNotifications: false))
        #expect(store.finishJump(
            autopilot: ["ap.scroll"], wants: ["w.make"], firstMove: "Write 500 words every day", askNotifications: false
        ))
        #expect(store.state.hasStarted)
        #expect(store.state.commitments.count == 1)
        #expect(!store.hasDoneDeepReset)
        #expect(!store.deepResetInProgress)

        store.openDeepReset()
        #expect(store.isDeepResetOpen)
        #expect(store.state.reset?.phase == .morning)
        store.setAnswer("Same desk, tired by 3", for: "av1")
        store.isDeepResetOpen = false
        // Coming back continues the same reset instead of starting over.
        store.openDeepReset()
        #expect(store.state.reset?.answers["av1"] == "Same desk, tired by 3")
        await store.flush()
        #expect(try await repo.load().direction.vision == "I make things every day")
    }

    @Test("A ChatGPT/Claude import is saved, survives a relaunch and can be forgotten (spec 0004)")
    func aboutYouImport() async throws {
        let (store, repo) = await makeStore()
        #expect(!store.importAboutYou("Sure!"))
        #expect(store.importAboutYou(Samples.aboutYou))
        #expect(store.state.aboutYou?.moves.first == "Publish your oldest draft by 9pm")
        await store.flush()
        #expect(try await repo.load().aboutYou?.sections.count == 9)
        store.removeAboutYou()
        await store.flush()
        #expect(try await repo.load().aboutYou == nil)
    }

    @Test("Save failure shows an error and keeps the text; retry clears it")
    func saveFailure() async {
        let repo = InMemoryLifeRepository(LifeState(), failNextSave: true)
        let (store, _) = await makeStore(repository: repo)
        store.startReset()
        await store.flush()
        #expect(store.saveError != nil)
        #expect(store.state.reset != nil)
        await store.flush()
        #expect(store.saveError == nil)
    }

    @Test("A failed load never saves over the existing data")
    func failedLoadDoesNotSave() async {
        let repo = UnreadableRepository()
        let store = LifeStore(
            repository: repo,
            clock: FixedClock(Date(timeIntervalSince1970: 1_796_300_000)),
            notifications: NoNotifications(),
            model: ScriptedLanguageModel(available: false)
        )
        await store.load()
        store.startReset()
        await store.flush()
        #expect(store.loadState != .ready)
        #expect(await repo.saves == 0)
    }

    @Test("Adding a commitment while Koe waits for a reason still adds it")
    func addWhileAwaitingReason() async {
        var state = LifeState()
        state.settings.onboardingDone = true
        let (store, _) = await makeStore(state)
        store.mutate { $0.coach.awaitingReasonFor = UUID() }
        await store.addCommitment("Call the bank tomorrow")
        #expect(store.state.commitments.contains { $0.title == "Call the bank" })
        #expect(store.state.coach.awaitingReasonFor != nil)
    }

    @Test("Autopilot checks only use what's left of the window")
    func interruptWindowFromNow() async {
        let now = Date(timeIntervalSince1970: 1_796_300_000)
        let (store, _) = await makeStore(now: now)
        store.startReset()
        _ = await store.startDay(interrupts: 4, from: now.addingTimeInterval(-6 * 3600), to: now.addingTimeInterval(2 * 3600))
        let times = store.state.reset?.interruptTimes ?? []
        #expect(times.count == 4)
        #expect(times.allSatisfy { $0 > now })
        _ = await store.startDay(interrupts: 4, from: now.addingTimeInterval(-8 * 3600), to: now.addingTimeInterval(-3600))
        #expect(store.state.reset?.interruptTimes.isEmpty == true)
    }

    @Test("Finishing the reset starts the coach with commitments")
    func finish() async {
        let (store, _) = await makeStore()
        store.startReset()
        store.updatePlan { $0 = Samples.plan() }
        #expect(store.finishReset())
        #expect(store.state.hasStarted)
        #expect(store.state.commitments.count == 3)
        #expect(!store.state.thread.isEmpty)
    }

    @Test("Saying something adds a commitment via the parser when AI is off")
    func capture() async {
        var state = LifeState()
        state.settings.onboardingDone = true
        let (store, _) = await makeStore(state)
        await store.say("call mom tomorrow")
        #expect(store.state.commitments.map(\.title) == ["Call mom"])
    }

    @Test("Plan suggestion fills only empty fields")
    func suggestion() async {
        let reply = "IDENTITY: I am new\nGOAL: g\nFOCUS: f\nCOMMIT: write daily"
        let (store, _) = await makeStore(model: ScriptedLanguageModel(replies: [reply]))
        store.startReset()
        store.updatePlan { $0.identity = "I am mine" }
        let error = await store.suggestPlan()
        #expect(error == nil)
        #expect(store.state.reset?.plan.identity == "I am mine")
        #expect(store.state.reset?.plan.yearGoal == "g")
    }

    @Test("Sample state has history and a coach thread")
    func samples() {
        let state = Samples.activeState(now: Date(timeIntervalSince1970: 1_796_300_000))
        #expect(state.hasStarted)
        #expect(state.commitments.count == 4)
        #expect(state.path?.current?.commitmentID != nil)
        #expect(!state.thread.isEmpty)
    }

    @Test("Path draft uses the model, and falls back to a template")
    func pathDraft() async {
        var state = LifeState()
        state.settings.onboardingDone = true
        let (store, _) = await makeStore(state, model: ScriptedLanguageModel(replies: [Samples.pathReply]))
        let (path, notice) = await store.draftPath(destination: "Angel investor", startingPoint: "PM")
        #expect(notice == nil)
        #expect(path.jumps.first?.title == "Learn how angel deals work")
        #expect(store.state.path == nil)

        let (offline, _) = await makeStore(state)
        let (template, _) = await offline.draftPath(destination: "Angel investor", startingPoint: "PM")
        #expect(template.jumps.count == 4)
    }

    @Test("The sample store only gives the angel-investor path to an angel-investor goal")
    func samplePathFitsGoal() async {
        let store = LifeStore.preview()
        let (angel, _) = await store.draftPath(destination: "An angel investor", startingPoint: "PM")
        #expect(angel.jumps.first?.title == "Learn how angel deals work")
        let (other, notice) = await store.draftPath(destination: "Hedge fund systems CTO", startingPoint: "Financial systems lead")
        #expect(other.destination == "Hedge fund systems CTO")
        #expect(!other.jumps.contains { $0.title.lowercased().contains("angel") })
        // The scripted model reads as unavailable for other goals, so it's the template without an error notice.
        #expect(notice == nil)
    }

    @Test("With Claude set up, Your Path maps even without Apple Intelligence, and other agents stay on-device")
    func claudeMapsPath() async {
        var state = Samples.activeState(now: .now)
        state.path = nil
        let store = LifeStore.seeded(state, aiAvailable: false, usesClaude: true)
        #expect(store.pathUsesClaude)
        #expect(store.pathAIAvailable)
        #expect(!store.aiAvailable)
        let (path, notice) = await store.draftPath(destination: "Hedge fund systems CTO", startingPoint: "Engineer")
        #expect(path.jumps.first?.title == "Learn how angel deals work") // the scripted stand-in for Claude
        #expect(notice == nil)
        #expect(!store.aiAvailable)
    }

    @Test("Saving a path adds a commitment for its first jump; completing moves on")
    func pathSave() async throws {
        var state = LifeState()
        state.settings.onboardingDone = true
        let (store, _) = await makeStore(state)
        store.savePath(Samples.investorPath(now: store.now))
        let current = try #require(store.state.path?.current)
        #expect(current.title == "Save a $25k investing fund")
        #expect(current.commitmentID != nil)
        store.completeJump(current.id)
        #expect(store.state.path?.current?.title == "Join a syndicate")
    }
}

/// Fails every load, like a file from a newer app version, and counts saves.
private actor UnreadableRepository: LifeRepository {
    struct Unreadable: Error {}
    private(set) var saves = 0

    func load() async throws -> LifeState {
        throw Unreadable()
    }

    func save(_: LifeState) async throws {
        saves += 1
    }
}
