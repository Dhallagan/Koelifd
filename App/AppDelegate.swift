import Core
import LifeKit
import UIKit
import UserNotifications

/// Receives notification taps and Done / Tomorrow / Drop actions and routes them to the store.
@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// Set by the app once the store exists. Responses that arrived earlier are applied then.
    var store: LifeStore? {
        didSet { Task { await drainPending() } }
    }

    /// Done / Tomorrow / Drop taps that came in before the store was set or loaded (cold launch).
    private var pending: [(category: String, reference: String, action: String, delivered: Date)] = []

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories(UserNotificationScheduler.categories)
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        await refresh()
        return [.banner, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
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
        if store.loadState != .ready { await store.load() }
        let queued = pending
        pending.removeAll()
        for response in queued {
            await route(category: response.category, reference: response.reference, action: response.action, delivered: response.delivered)
        }
    }

    private func route(category: String, reference: String, action: String, delivered: Date) async {
        guard let store else {
            pending.append((category, reference, action, delivered))
            return
        }
        // A cold launch from a notification action can land before the saved state is read.
        if store.loadState != .ready { await store.load() }
        guard store.loadState == .ready else { return }
        switch category {
        case PlannedNotification.Category.checkIn.rawValue:
            guard let id = UUID(uuidString: reference) else { break }
            let day = DayKey(delivered, calendar: store.calendar)
            switch action {
            case UserNotificationScheduler.doneAction: store.answer(.done, commitmentID: id, day: day)
            case UserNotificationScheduler.tomorrowAction: store.answer(.notToday, commitmentID: id, day: day)
            case UserNotificationScheduler.dropAction: store.answer(.dropped, commitmentID: id, day: day)
            default: store.refresh()
            }
        case PlannedNotification.Category.interrupt.rawValue:
            store.pendingInterruptID = reference
        default:
            store.refresh()
        }
        // Background actions can be the last thing that runs before suspension.
        await store.flush()
    }
}
