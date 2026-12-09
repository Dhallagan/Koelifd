import AgentKit
import Core
import Foundation
import Observation
import os

/// The single source of truth for the app. Features call intents; the store mutates `LifeState`
/// through Core's pure rules, keeps the coach up to date, saves, and reschedules notifications.
@MainActor
@Observable
public final class LifeStore {
    public enum LoadState: Equatable {
        case loading
        case ready
        case failed(String)
    }

    public private(set) var state: LifeState
    public private(set) var loadState: LoadState = .loading
    /// Set when a save fails; the UI shows a banner with Retry. Typed text is never lost (it stays in `state`).
    public private(set) var saveError: String?
    /// Set when the plan or capture agent is working.
    public private(set) var isThinking = false
    public private(set) var aiAvailable = false
    /// Whether Your Path can be mapped by a model: Claude through the proxy when it's set up
    /// (ADR 0003), otherwise the on-device model. Kept apart from `aiAvailable`, which the
    /// on-device-only plan and capture agents use.
    public private(set) var pathAIAvailable = false
    /// True when Your Path is mapped by Claude through our proxy, so the editor can say what's sent.
    public let pathUsesClaude: Bool
    /// Interrupt question opened from a notification.
    public var pendingInterruptID: String?
    /// The full 1-day reset, opened from the coach after the 60-second jump ("go deeper").
    /// Not saved: a relaunch lands in the coach, which offers to continue.
    public var isDeepResetOpen = false
    /// "What your AI knows" (spec 0004), opened from the coach's toolbar. Not saved.
    public var isAboutYouOpen = false
    /// Opens the jump on its first question instead of the welcome. Set for seeded states; the
    /// welcome also steps aside on its own once there's an import or a reset to come back to.
    public var jumpSkipsWelcome = false

    private let repository: any LifeRepository
    private let clock: any DateProviding
    private let notifications: any NotificationScheduling
    private let planAgent: PlanAgent
    private let captureAgent: CaptureAgent
    private let pathAgent: PathAgent
    /// Koe's writer, server and push state (the persistent agent's outside world).
    public let agent: KoeServices
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var scheduling: Task<Void, Never>?
    @ObservationIgnored private var scheduleGeneration = 0
    private let logger = Logger(subsystem: "app.koelife", category: "store")

    public init(
        repository: any LifeRepository,
        clock: any DateProviding,
        notifications: any NotificationScheduling,
        model: any LanguageModelProvider,
        remotePaths: (any RemotePathMapping)? = nil,
        agent: KoeServices? = nil,
        initialState: LifeState = LifeState()
    ) {
        self.agent = agent ?? KoeServices()
        self.repository = repository
        self.clock = clock
        self.notifications = notifications
        planAgent = PlanAgent(model: model)
        captureAgent = CaptureAgent(model: model, calendar: clock.calendar)
        pathAgent = PathAgent(model: model, remote: remotePaths)
        pathUsesClaude = remotePaths != nil
        state = initialState
    }

    public var now: Date {
        clock.now
    }

    public var calendar: Calendar {
        clock.calendar
    }

    public var today: DayKey {
        DayKey(clock.now, calendar: clock.calendar)
    }

    // MARK: Lifecycle

    /// Safe to call from more than one place at once (app launch and a notification action):
    /// callers share one read of the saved state.
    public func load() async {
        if let loadTask {
            return await loadTask.value
        }
        let task = Task { await performLoad() }
        loadTask = task
        await task.value
        loadTask = nil
    }

    private func performLoad() async {
        loadState = .loading
        do {
            state = try await repository.load()
            loadState = .ready
            aiAvailable = await planAgent.isAvailable()
            pathAIAvailable = await pathAgent.isAvailable()
            // Loading isn't the person opening the app: a background launch loads too.
            // The scene becoming active sends `.opened`.
            refresh(.tick)
        } catch {
            logger.error("Load failed: \(error.localizedDescription, privacy: .public)")
            loadState = .failed(String(localized: "Couldn't open your data. Nothing was deleted."))
        }
    }

    /// Previews and seeded states start already loaded.
    func markReady(aiAvailable: Bool, pathAIAvailable: Bool? = nil) {
        loadState = .ready
        self.aiAvailable = aiAvailable
        self.pathAIAvailable = pathAIAvailable ?? aiAvailable
    }

    /// Runs Koe: brings the coach up to date, delivers what's due, runs the heartbeat checklist.
    /// Call on launch, foreground, notification taps and the open-app tick.
    public func refresh(_ trigger: KoeTrigger = .tick) {
        mutate { KoeRuntime.handle(trigger, in: &$0, at: self.now, calendar: self.calendar) }
        afterRun()
    }

    /// Saves immediately (e.g. when the app goes to the background).
    public func flush() async {
        saveTask?.cancel()
        await save()
    }

    public func retrySave() {
        Task { await flush() }
    }

    // MARK: Reset day

    public func startReset() {
        mutate { $0.reset = ResetSession(startedAt: self.now) }
    }

    /// Sets aside a reset started before onboarding (it had no way out but its last screen):
    /// the jump opens, every answer stays, and the coach offers to continue it afterwards.
    public func setResetAside() {
        // Rescheduling drops the day's interrupts while the reset waits.
        mutate { ResetFlow.setAside(&$0, at: self.now) }
    }

    public func skipReset() {
        mutate { ResetFlow.skip(&$0, at: self.now, calendar: self.calendar) }
        refresh()
        // Skipping goes straight to the coach, which only works if check-ins can be delivered.
        Task { _ = await notifications.requestAuthorization(); reschedule() }
    }

    public func setAnswer(_ text: String, for promptID: String) {
        mutate(reschedule: false) { $0.reset?.answers[promptID] = text }
    }

    public func moveMorning(by delta: Int) {
        mutate(reschedule: false) { state in
            guard var reset = state.reset else { return }
            reset.morningIndex = min(max(reset.morningIndex + delta, 0), Prompts.morning.count - 1)
            state.reset = reset
        }
    }

    public func finishMorning() {
        mutate(reschedule: false) { $0.reset?.phase = .day }
    }

    /// Schedules today's interrupts. Returns whether notifications are allowed (AC: works either way).
    @discardableResult
    public func startDay(interrupts count: Int, from start: Date, to end: Date) async -> Bool {
        let allowed = count > 0 ? await notifications.requestAuthorization() : false
        // Only the rest of the window counts: a start in the past moves to now, and a window that
        // has already ended schedules nothing, which keeps the "When" controls on screen to fix it.
        let from = max(start, now.addingTimeInterval(60))
        mutate { state in
            state.reset?.interruptTimes = allowed ? NotificationPlanner.interruptTimes(count: count, start: from, end: end) : []
        }
        return allowed
    }

    public func setInterruptAnswer(_ text: String, for promptID: String) {
        mutate { $0.reset?.interruptAnswers[promptID] = text }
    }

    public func startEvening() {
        mutate { $0.reset?.phase = .evening }
    }

    public func setBlockers(_ text: String) {
        mutate(reschedule: false) { $0.reset?.blockers = text }
    }

    public func setCompression(_ text: String) {
        mutate(reschedule: false) { $0.reset?.compression = text }
    }

    public func updatePlan(_ change: (inout PlanDraft) -> Void) {
        mutate(reschedule: false) { state in
            guard var plan = state.reset?.plan else { return }
            change(&plan)
            state.reset?.plan = plan
        }
    }

    /// Asks the on-device model for a plan draft. Returns an error message to show, or nil on success.
    public func suggestPlan() async -> String? {
        guard let session = state.reset else { return nil }
        isThinking = true
        defer { isThinking = false }
        do {
            let suggestion = try await planAgent.suggest(for: session, about: state.aboutYou)
            updatePlan { plan in
                if plan.identity.isEmpty {
                    plan.identity = suggestion.identity
                }
                if plan.yearGoal.isEmpty {
                    plan.yearGoal = suggestion.yearGoal
                }
                if plan.monthFocus.isEmpty {
                    plan.monthFocus = suggestion.monthFocus
                }
                if plan.filledCommitments.isEmpty {
                    plan.commitments = suggestion.commitments
                }
            }
            return nil
        } catch AgentError.timedOut {
            return String(localized: "That took too long. Write it yourself; you know it best.")
        } catch {
            return String(localized: "Couldn't draft it right now. Write it in your own words.")
        }
    }

    @discardableResult
    public func finishReset() -> Bool {
        var finished = false
        mutate { finished = ResetFlow.finish(&$0, at: self.now, calendar: self.calendar) }
        if finished {
            isDeepResetOpen = false
            Task { _ = await notifications.requestAuthorization(); reschedule() }
        }
        return finished
    }

    // MARK: Coach

    public func say(_ text: String) async {
        if koeTakes(text) {
            return
        }
        var drafts: [CommitmentParser.Draft] = []
        let awaitingReason = state.pendingReasonFor
        mutate { drafts = CoachEngine.userSaid(text, in: &$0, at: self.now, calendar: self.calendar) }
        if let awaitingReason {
            return koeHeard(reason: text, for: awaitingReason)
        }
        if aiAvailable, state.settings.aiHelpEnabled {
            isThinking = true
            drafts = await captureAgent.extract(text, today: today, fallback: drafts)
            isThinking = false
        }
        let final = drafts
        mutate { CoachEngine.add(final, in: &$0, at: self.now) }
        // Something already past its check-in time gets its card now, not on the next launch.
        refresh()
    }

    /// An explicit "add this commitment" (the New commitment sheet). Unlike `say`, it never
    /// becomes the answer to a pending "what's in the way?" question.
    public func addCommitment(_ text: String) async {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        var drafts = CommitmentParser(calendar: calendar).parse(text, today: today)
        if drafts.isEmpty {
            drafts = [CommitmentParser.Draft(title: text, schedule: .once(due: nil), checkInTime: .evening)]
        }
        if aiAvailable, state.settings.aiHelpEnabled {
            isThinking = true
            drafts = await captureAgent.extract(text, today: today, fallback: drafts)
            isThinking = false
        }
        let final = drafts
        mutate { CoachEngine.add(final, in: &$0, at: self.now) }
        // Something already past its check-in time gets its card now, not on the next launch.
        refresh()
    }

    /// A spoken brain dump: sorted into commitments (refined by the capture agent when available)
    /// and thoughts that are echoed back. While waiting for a reason, it's treated as the reason.
    public func brainDump(_ text: String, seconds: Int = 0) async {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        guard state.pendingReasonFor == nil else { return await say(text) }
        // A spoken answer to Koe's own question (smallest version, next boss fight) goes to Koe.
        if koeTakes(text) {
            return
        }
        var sorted = BrainDump.sort(text, today: today, calendar: calendar)
        mutate { $0.thread.append(ThreadMessage(at: self.now, author: .user, text: text, kind: .voiceNote(seconds: seconds))) }
        if aiAvailable, state.settings.aiHelpEnabled {
            isThinking = true
            sorted.commitments = await captureAgent.extract(text, today: today, fallback: sorted.commitments)
            isThinking = false
        }
        let final = sorted
        mutate {
            CoachEngine.add(final.commitments, in: &$0, at: self.now)
            CoachEngine.keepThoughts(final.thoughts, in: &$0, at: self.now)
        }
        refresh()
    }

    public func answer(_ outcome: Outcome, commitmentID: UUID, day: DayKey) {
        mutate {
            CoachEngine.answer(outcome, commitmentID: commitmentID, day: day, in: &$0, at: self.now, calendar: self.calendar)
            $0.koe.noteActivity(at: self.now)
        }
    }

    public func undo(messageID: UUID) {
        mutate { CoachEngine.undoAdded(messageID: messageID, in: &$0) }
    }

    public func drop(_ commitmentID: UUID) {
        answer(.dropped, commitmentID: commitmentID, day: today)
    }

    public func adopt(_ draft: CommitmentParser.Draft) {
        mutate { CoachEngine.add([draft], in: &$0, at: self.now) }
    }

    public func setAIHelp(_ enabled: Bool) {
        mutate(reschedule: false) { $0.settings.aiHelpEnabled = enabled }
    }

    // MARK: Plumbing

    /// Applies a change, then saves (debounced) and reschedules notifications.
    public func mutate(reschedule shouldReschedule: Bool = true, _ change: (inout LifeState) -> Void) {
        var copy = state
        change(&copy)
        guard copy != state else { return }
        state = copy
        scheduleSave()
        if shouldReschedule {
            reschedule()
        }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            await self?.save()
        }
    }

    private func save() async {
        // Never write before a successful load: after a failed load `state` is empty,
        // and saving it would overwrite the user's real (but unreadable right now) data.
        guard loadState == .ready else { return }
        do {
            try await repository.save(state)
            saveError = nil
        } catch {
            logger.error("Save failed: \(error.localizedDescription, privacy: .public)")
            saveError = String(localized: "Couldn't save. Your words are still here.")
        }
    }

    /// Replacements run one at a time, and a plan superseded while it waited is skipped,
    /// so an older plan can never finish adding requests after a newer one cleared them.
    private func reschedule() {
        let plan = NotificationPlanner.plan(for: state, from: now, calendar: calendar, koeFromServer: agent.serverDelivers)
        let notifications = notifications
        let previous = scheduling
        scheduleGeneration += 1
        let generation = scheduleGeneration
        scheduling = Task {
            await previous?.value
            guard generation == scheduleGeneration else { return }
            await notifications.replaceAll(with: plan)
        }
    }
}

// MARK: Your Path

public extension LifeStore {
    /// Drafts the jumps with Claude through the proxy when it's set up (ADR 0003), else the on-device model. Falls back to a template to
    /// fill by hand.
    /// Returns the draft to edit (nothing is saved until `savePath`) and an optional notice.
    func draftPath(destination: String, startingPoint: String) async -> (PathMap, String?) {
        let fallback = PathPlanner.template(destination: destination, startingPoint: startingPoint, at: now)
        // Apple Intelligence can be turned on or off while the app runs: ask again before each map.
        pathAIAvailable = await pathAgent.isAvailable()
        guard pathAIAvailable, state.settings.aiHelpEnabled else { return (fallback, nil) }
        isThinking = true
        defer { isThinking = false }
        do {
            let path = try await pathAgent.suggest(
                destination: destination, startingPoint: startingPoint,
                context: PathPlanner.context(from: state), now: now
            )
            return (path, nil)
        } catch AgentError.unavailable {
            pathAIAvailable = false
            return (fallback, nil)
        } catch {
            return (fallback, String(localized: "Couldn't map it right now, so here's a template. Make each jump yours."))
        }
    }

    func savePath(_ path: PathMap) {
        mutate { PathPlanner.set(path, in: &$0, at: self.now, calendar: self.calendar) }
    }

    func completeJump(_ id: UUID) {
        mutate { PathPlanner.complete(id, in: &$0, at: self.now, calendar: self.calendar) }
    }

    func reopenJump(_ id: UUID) {
        mutate { PathPlanner.reopen(id, in: &$0, at: self.now, calendar: self.calendar) }
    }
}

// MARK: 60-second jump

/// An extension in this file so it can reach the store's private scheduling.
public extension LifeStore {
    /// Finishes the jump and starts the coach. `askNotifications` is true only after the soft ask
    /// ("Turn on check-ins"), so the system prompt never appears cold.
    @discardableResult
    func finishJump(
        autopilot: [String], wants: [String], ownAutopilot: String = "", ownWant: String = "",
        firstMove: String, askNotifications: Bool
    ) -> Bool {
        var finished = false
        mutate(reschedule: false) {
            finished = ResetFlow.finishJump(
                &$0, autopilot: autopilot, wants: wants, ownAutopilot: ownAutopilot, ownWant: ownWant,
                firstMove: firstMove, at: self.now, calendar: self.calendar
            )
        }
        guard finished else { return false }
        Task {
            if askNotifications {
                _ = await notifications.requestAuthorization()
            }
            reschedule()
        }
        return true
    }

    /// Whether the full reset has been finished at least once.
    var hasDoneDeepReset: Bool {
        state.reset?.finishedAt != nil
    }

    /// Whether a full reset is under way (started from the coach and not finished).
    var deepResetInProgress: Bool {
        guard let phase = state.reset?.phase else { return false }
        return phase != .done
    }

    /// Opens the full 1-day reset from the coach: starts it, or continues one under way.
    func openDeepReset() {
        if !deepResetInProgress {
            startReset()
        } else if state.reset?.setAsideAt != nil {
            // Picking a set-aside reset back up: its interrupts come back too.
            mutate { $0.reset?.setAsideAt = nil }
        }
        isDeepResetOpen = true
    }
}

extension LifeStore {
    /// Reschedules, after asking for notification permission when `ask` is true (the first time
    /// the coach starts, so check-ins can be delivered).
    func reschedule(askingPermission ask: Bool) {
        Task {
            if ask {
                _ = await notifications.requestAuthorization()
            }
            reschedule()
        }
    }
}
