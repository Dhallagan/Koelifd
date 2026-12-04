import Core
import LifeKit
import UIKit
import UserNotifications

/// Receives notification taps and Done / Tomorrow / Drop actions and routes them to the store.
@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// Set by the app once the store exists.
    var store: LifeStore?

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

    private func route(category: String, reference: String, action: String, delivered: Date) async {
        guard let store else { return }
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
