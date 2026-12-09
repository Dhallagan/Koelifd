import AgentKit
import Core
import Foundation
import Observation
import os

/// Koe's links to the outside: the model that words its messages, the server that pushes them
/// while the app is closed, and this phone's push token.
@MainActor
@Observable
public final class KoeServices {
    public enum CloudStatus: Equatable {
        /// No server set up in Secrets.local.xcconfig: Koe uses local notifications only.
        case off
        /// Server set up, waiting for iOS to hand over a push token.
        case waitingForPush
        case synced(Date)
        case failed
    }

    let writer: KoeWriter?
    let cloud: (any KoeCloudSyncing)?
    let pushEnvironment: String
    public internal(set) var pushToken: String?
    public internal(set) var cloudStatus: CloudStatus
    @ObservationIgnored var lastWrite: Date?
    /// Set by the first successful sync. A later failed sync doesn't hand delivery back to the
    /// phone: the server still holds the last snapshot and keeps sending it.
    @ObservationIgnored var serverHasSnapshot = false
    @ObservationIgnored var working = false
    /// One sync at a time; a change made meanwhile is sent right after, so the server ends on the latest state.
    /// The scene became active before the saved state loaded: apply `.opened` once it has.
    @ObservationIgnored var openedBeforeLoad = false
    @ObservationIgnored var syncing = false
    @ObservationIgnored var syncAgain = false

    public init(writer: KoeWriter? = nil, cloud: (any KoeCloudSyncing)? = nil, pushEnvironment: String = "production") {
        self.writer = writer
        self.cloud = cloud
        self.pushEnvironment = pushEnvironment
        cloudStatus = cloud == nil ? .off : .waitingForPush
    }

    /// Whether Claude can write Koe's messages in this build (server or direct key).
    public var canUseClaude: Bool {
        writer?.hasRemote ?? false
    }

    /// True once the server holds the plan and this phone's token: it sends Koe's messages by push.
    var serverDelivers: Bool {
        serverHasSnapshot && pushToken != nil
    }
}

public extension LifeStore {
    /// Runs Koe: brings the coach up to date, delivers what's due, runs the heartbeat checklist.
    /// Call on launch, foreground, notification taps and the open-app tick.
    func refresh(_ trigger: KoeTrigger = .tick) {
        // Opened before the saved state loaded: apply it to that state, not the empty one.
        guard loadState == .ready || trigger != .opened else {
            agent.openedBeforeLoad = true
            return
        }
        mutate { KoeRuntime.handle(trigger, in: &$0, at: self.now, calendar: self.calendar) }
        afterRun()
    }

    /// Loading alone isn't the person opening the app (a background launch loads too), unless
    /// the scene became active while it loaded.
    internal func refreshAfterLoad() {
        // The server already holds a plan from an earlier launch: it still delivers.
        agent.serverHasSnapshot = state.koe.cloudSnapshot != nil
        let opened = agent.openedBeforeLoad
        agent.openedBeforeLoad = false
        refresh(opened ? .opened : .tick)
    }

    /// The background heartbeat (iOS app refresh or a wake push): the run is saved in the inbox
    /// first, so if iOS cuts it off the next launch finishes it.
    func heartbeat() async {
        mutate(reschedule: false) { KoeRuntime.enqueue(.heartbeat, in: &$0, at: self.now) }
        await flush()
        mutate { KoeRuntime.drain(&$0, at: self.now, calendar: self.calendar) }
        await writeAhead(force: true)
        await syncCloud()
        await flush()
    }

    /// iOS gave us a push token.
    func setPushToken(_ token: String) {
        agent.pushToken = token
        Task { await syncCloud() }
    }

    // MARK: Proposals and conversation

    /// The person tapped an option on one of Koe's proposals.
    func decide(_ approvalID: UUID, option: Int) {
        var openReset = false
        mutate { openReset = KoeRuntime.decide(approvalID, option: option, in: &$0, at: self.now, calendar: self.calendar) }
        // A decided boss fight takes its alerts off the server.
        Task { await syncCloud() }
        if openReset {
            openDeepReset()
        }
    }

    /// Koe takes the message when it's waiting on its own question. Returns true if it did.
    internal func koeTakes(_ text: String) -> Bool {
        var handled = false
        mutate {
            handled = KoeRuntime.intercept(text, in: &$0, at: self.now, calendar: self.calendar)
            // Anything the person writes is an answer, so the last message counts as engaged.
            $0.koe.noteActivity(at: self.now)
        }
        return handled
    }

    /// After a "Tomorrow" reason: remember it and book a follow-up for the morning.
    internal func koeHeard(reason: String, for commitmentID: UUID) {
        mutate {
            KoeRuntime.afterReason(reason, for: commitmentID, in: &$0, at: self.now, calendar: self.calendar)
            $0.koe.noteActivity(at: self.now)
        }
    }

    // MARK: Settings (governance)

    func setKoePaused(_ paused: Bool) {
        mutate { $0.koe.policy.paused = paused }
        Task { await syncCloud() }
    }

    func setQuietHours(start: Int, end: Int) {
        mutate {
            $0.koe.policy.quietStart = TimeOfDay(hour: start)
            $0.koe.policy.quietEnd = TimeOfDay(hour: end)
        }
        Task { await syncCloud() }
    }

    func setDailyBudget(_ budget: Int) {
        mutate { $0.koe.policy.dailyBudget = min(max(budget, 1), 8) }
        Task { await syncCloud() }
    }

    func setInterruptsPerDay(_ count: Int) {
        mutate {
            $0.koe.policy.interruptsPerDay = min(max(count, 0), 3)
            $0.koe.interruptAdjustment = 0
        }
        Task { await syncCloud() }
    }

    func setClaudeWrites(_ enabled: Bool) {
        mutate(reschedule: false) {
            $0.koe.policy.claudeWrites = enabled
            $0.koe.rewrites = [:]
            $0.koe.cloudSafeRewrites = []
        }
        Task { await writeAhead(force: true) }
    }

    func setCheck(_ check: HeartbeatItem.Check, enabled: Bool) {
        mutate {
            guard let index = $0.koe.heartbeat.firstIndex(where: { $0.check == check }) else { return }
            $0.koe.heartbeat[index].enabled = enabled
            $0.koe.heartbeat[index].note = ""
        }
        Task { await syncCloud() }
    }

    // MARK: Memory (feedback)

    func forgetMemory(_ id: UUID) {
        mutate(reschedule: false) { $0.koe.forget(id) }
    }

    func correctMemory(_ id: UUID, text: String) {
        mutate(reschedule: false) { $0.koe.correct(id, text: text, at: self.now) }
    }

    func addMemory(_ text: String) {
        mutate(reschedule: false) {
            $0.koe.remember(text, key: "told.\(UUID().uuidString.prefix(8))", scope: .user, source: .feedback, at: self.now)
        }
    }

    // MARK: The game

    func updateGame(_ change: (inout Game) -> Void) {
        mutate { state in
            var game = state.koe.game
            change(&game)
            state.koe.game = game
            state.koe.rewrites = [:]
        }
        Task { await syncCloud() }
    }

    func startBossFight(_ title: String, endsOn: DayKey) {
        updateGame { GameRules.start(&$0, title: title, today: self.today, endsOn: endsOn, calendar: self.calendar) }
    }

    func toggleQuest(_ commitmentID: UUID) {
        updateGame { game in
            guard var boss = game.boss else { return }
            if boss.quests.contains(commitmentID) {
                boss.quests.remove(commitmentID)
            } else {
                boss.quests.insert(commitmentID)
            }
            game.boss = boss
        }
    }

    // MARK: Plumbing

    /// After a run: reword what's coming up and update the server, at most every 10 minutes.
    internal func afterRun() {
        guard !agent.working else { return }
        if let last = agent.lastWrite, now.timeIntervalSince(last) < 600 {
            return
        }
        Task {
            await writeAhead(force: false)
            await syncCloud()
        }
    }

    /// Asks the model to reword the next day's messages in the person's voice. Keeps fixed wording on any failure.
    internal func writeAhead(force: Bool) async {
        guard let writer = agent.writer, state.settings.aiHelpEnabled, !agent.working else { return }
        if !force, let last = agent.lastWrite, now.timeIntervalSince(last) < 600 {
            return
        }
        let pending = KoeContext.pendingRewrites(in: state, from: now, calendar: calendar)
        agent.lastWrite = now
        guard !pending.isEmpty else { return }
        agent.working = true
        defer { agent.working = false }
        let snapshot = state
        let written = await writer.rewrites(for: pending, in: snapshot)
        // The state may have moved on while the model ran (a new boss fight, a switched writer):
        // keep only rewrites whose draft is still exactly what Koe would send now.
        guard state.koe.policy.claudeWrites == snapshot.koe.policy.claudeWrites else { return }
        let current = KoeContext.pendingRewrites(in: state, from: now, calendar: calendar)
        let rewrites = written.filter { id, _ in
            guard let draft = pending.first(where: { $0.id == id })?.text else { return false }
            return current.contains { $0.id == id && $0.text == draft }
        }
        guard !rewrites.isEmpty else { return }
        // The writer uses Claude (egress-safe fields only) or the on-device model for the whole batch.
        let fromClaude = snapshot.koe.policy.claudeWrites && writer.hasRemote
        mutate {
            $0.koe.rewrites.merge(rewrites) { _, new in new }
            for schedule in pending where rewrites[schedule.id] != nil {
                $0.koe.rewriteSources[schedule.id] = schedule.text
            }
            if fromClaude {
                $0.koe.cloudSafeRewrites.formUnion(rewrites.keys)
            } else {
                $0.koe.cloudSafeRewrites.subtract(rewrites.keys)
            }
        }
    }

    /// Sends the server the next few days of Koe's messages, when it changed.
    internal func syncCloud() async {
        guard !agent.syncing else {
            agent.syncAgain = true
            return
        }
        agent.syncing = true
        defer { agent.syncing = false }
        repeat {
            agent.syncAgain = false
            await syncOnce()
        } while agent.syncAgain
    }

    private func syncOnce() async {
        guard let cloud = agent.cloud, let token = agent.pushToken, loadState == .ready else { return }
        let snapshot = KoeCloudSnapshot.make(
            for: state,
            deviceToken: token,
            environment: agent.pushEnvironment,
            from: now,
            calendar: calendar,
            keeping: state.koe.cloudSnapshot
        )
        guard snapshot != state.koe.cloudSnapshot else {
            agent.serverHasSnapshot = true
            return
        }
        do {
            try await cloud.sync(snapshot)
            mutate(reschedule: false) { $0.koe.cloudSnapshot = snapshot }
            agent.serverHasSnapshot = true
            agent.cloudStatus = .synced(now)
        } catch {
            Logger(subsystem: "app.koelife", category: "koe").error("Sync failed: \(error.localizedDescription, privacy: .public)")
            agent.cloudStatus = .failed
        }
        // What the server holds changed: local notifications cover everything else.
        reschedule(askingPermission: false)
    }
}

public extension LifeStore {
    /// "What should I do now?": Koe answers with the one open thing for today.
    func askWhatNow() {
        mutate { CoachEngine.askNextMove(in: &$0, at: self.now, calendar: self.calendar) }
    }
}
