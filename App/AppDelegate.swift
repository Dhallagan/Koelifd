import Core
import LifeKit
import UIKit
import UserNotifications

/// Receives notification taps and Done / Tomorrow / Drop actions and routes them to the store.
@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// The store the app built in `KoelifeApp.init`. The App struct is created on every launch,
    /// background ones included, while the window (and its `.task`) may never appear.
    static var launchStore: LifeStore?

    /// Set by the app once the store exists. Responses that arrived earlier are applied then.
    var store: LifeStore? {
        didSet {
            Task { await drainPending() }
            if let pushToken {
                store?.setPushToken(pushToken)
            }
        }
    }

    /// A push token that arrived before the store was set.
    private var pushToken: String?

    /// Done / Tomorrow / Drop taps that came in before the store was set or loaded (cold launch).
    private var pending: [PendingResponse] = []

    private struct PendingResponse {
        let category: String
        let reference: String
        let action: String
        let delivered: Date
    }

    func application(_: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories(UserNotificationScheduler.categories)
        Heartbeat.register { [weak self] in self?.store ?? Self.launchStore }
        // A background launch (silent push, app refresh) has no window: take the store from launch.
        if store == nil {
            store = Self.launchStore
        }
        // The token is needed to sync the server's plan, in the background too. iOS hands back the same token.
        if store?.agent.cloudStatus != .off {
            UIApplication.shared.registerForRemoteNotifications()
        }
        return true
    }

    // MARK: Push (Koe's server, ADR 0004)

    func application(_: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        pushToken = token
        store?.setPushToken(token)
    }

    func application(_: UIApplication, didFailToRegisterForRemoteNotificationsWithError _: any Error) {
        // No push entitlement yet (see Secrets.xcconfig): Koe keeps using local notifications.
    }

    /// A silent wake push from the server: run the heartbeat.
    func application(_: UIApplication, didReceiveRemoteNotification _: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        guard let store = store ?? Self.launchStore else { return .noData }
        if store.loadState != .ready {
            await store.load()
        }
        await store.heartbeat()
        return .newData
    }

    nonisolated func userNotificationCenter(
        _: UNUserNotificationCenter,
        willPresent _: UNNotification
    ) async -> UNNotificationPresentationOptions {
        await refresh()
        return [.banner, .sound]
    }

    nonisolated func userNotificationCenter(_: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let content = response.notification.request.content
        await route(
            category: content.categoryIdentifier,
            reference: content.userInfo["reference"] as? String ?? "",
            action: response.actionIdentifier,
            delivered: response.notification.date
        )
    }

    private func refresh() {
        store?.refresh()
    }

    private func drainPending() async {
        guard let store, !pending.isEmpty else { return }
        if store.loadState != .ready {
            await store.load()
        }
        let queued = pending
        pending.removeAll()
        for response in queued {
            await route(category: response.category, reference: response.reference, action: response.action, delivered: response.delivered)
        }
    }

    private func route(category: String, reference: String, action: String, delivered: Date) async {
        guard let store else {
            pending.append(PendingResponse(category: category, reference: reference, action: action, delivered: delivered))
            return
        }
        // A cold launch from a notification action can land before the saved state is read.
        if store.loadState != .ready {
            await store.load()
        }
        guard store.loadState == .ready else { return }
        switch category {
        case PlannedNotification.Category.checkIn.rawValue:
            answerCheckIn(reference: reference, action: action, delivered: delivered, in: store)
        case PlannedNotification.Category.interrupt.rawValue:
            store.pendingInterruptID = reference
            // After the 60-second jump the reset runs full screen over the coach; open it so the question shows.
            if store.state.hasStarted, store.deepResetInProgress {
                store.isDeepResetOpen = true
            }
        default:
            store.refresh(.notificationTapped)
        }
        // Background actions can be the last thing that runs before suspension.
        await store.flush()
    }

    private func answerCheckIn(reference: String, action: String, delivered: Date, in store: LifeStore) {
        guard let id = UUID(uuidString: reference) else { return }
        let day = DayKey(delivered, calendar: store.calendar)
        switch action {
        case UserNotificationScheduler.doneAction: store.answer(.done, commitmentID: id, day: day)
        case UserNotificationScheduler.tomorrowAction:
            // "Tomorrow" means the day after the tap, even when answering an older notification.
            store.answer(.notToday, commitmentID: id, day: max(day, store.today))
        case UserNotificationScheduler.dropAction: store.answer(.dropped, commitmentID: id, day: day)
        default: store.refresh(.notificationTapped)
        }
    }
}
