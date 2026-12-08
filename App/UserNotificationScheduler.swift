import Core
import Foundation
import os
import UserNotifications

/// Local notifications through UNUserNotificationCenter. Replaces the whole plan each time.
struct UserNotificationScheduler: NotificationScheduling {
    static let doneAction = "koelife.done"
    static let tomorrowAction = "koelife.tomorrow"
    static let dropAction = "koelife.drop"

    static var categories: Set<UNNotificationCategory> {
        let done = UNNotificationAction(
            identifier: doneAction,
            title: String(localized: "Done"),
            options: [],
            icon: .init(systemImageName: "checkmark")
        )
        let tomorrow = UNNotificationAction(
            identifier: tomorrowAction, title: String(localized: "Tomorrow"), options: [],
            icon: .init(systemImageName: "arrow.uturn.forward")
        )
        let drop = UNNotificationAction(
            identifier: dropAction, title: String(localized: "Drop"), options: [.destructive], icon: .init(systemImageName: "xmark")
        )
        return [
            UNNotificationCategory(
                identifier: PlannedNotification.Category.checkIn.rawValue,
                actions: [done, tomorrow, drop],
                intentIdentifiers: []
            ),
            UNNotificationCategory(identifier: PlannedNotification.Category.interrupt.rawValue, actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: PlannedNotification.Category.coach.rawValue, actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: PlannedNotification.Category.koe.rawValue, actions: [], intentIdentifiers: []),
        ]
    }

    private let logger = Logger(subsystem: "app.koelife", category: "notifications")

    func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            logger.error("Authorization failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func replaceAll(with plan: [PlannedNotification]) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        let calendar = Calendar.current
        for item in plan {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            content.categoryIdentifier = item.category.rawValue
            content.userInfo = ["reference": item.reference]
            content.interruptionLevel = item.category == .interrupt ? .timeSensitive : .active
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
            let request = UNNotificationRequest(
                identifier: item.id, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            )
            do {
                try await center.add(request)
            } catch {
                logger.error("Couldn't schedule \(item.id, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
