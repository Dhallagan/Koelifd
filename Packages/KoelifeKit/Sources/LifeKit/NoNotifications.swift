import Core

/// Does nothing. For previews, tests and `-ui-testing`.
public struct NoNotifications: NotificationScheduling {
    public let allow: Bool
    public init(allow: Bool = true) {
        self.allow = allow
    }

    public func requestAuthorization() async -> Bool {
        allow
    }

    public func replaceAll(with _: [PlannedNotification]) async {}
}
