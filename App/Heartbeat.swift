import BackgroundTasks
import LifeKit
import os

/// Koe's heartbeat on the phone: iOS wakes the app now and then (BGAppRefreshTask, roughly every
/// half hour at best, at iOS's discretion) so Koe runs even when the app isn't opened.
@MainActor
enum Heartbeat {
    static let identifier = "app.koelife.heartbeat"
    private static let logger = Logger(subsystem: "app.koelife", category: "heartbeat")

    /// Must run before launch finishes.
    static func register(store: @escaping @MainActor () -> LifeStore?) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: .main) { task in
            MainActor.assumeIsolated {
                handle(task, store: store())
            }
        }
    }

    /// Asks iOS for the next wake. Call when the app goes to the background and after each run.
    static func scheduleNext() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            logger.error("Couldn't schedule the heartbeat: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func handle(_ task: BGTask, store: LifeStore?) {
        scheduleNext()
        guard let store else {
            task.setTaskCompleted(success: false)
            return
        }
        let work = Task { @MainActor in
            if store.loadState != .ready {
                await store.load()
            }
            await store.heartbeat()
        }
        task.expirationHandler = { work.cancel() }
        Task { @MainActor in
            await work.value
            task.setTaskCompleted(success: !work.isCancelled)
        }
    }
}
