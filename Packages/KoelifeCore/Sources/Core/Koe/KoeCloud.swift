import Foundation

/// What the phone sends Koe's server (`server/`, on Vercel) so Koe can reach out while the app is
/// closed: the push token, the time zone and the next few days of Koe's own messages, already
/// worded. No journal answers, no slip reasons, no commitments, no thread.
public struct KoeCloudSnapshot: Codable, Sendable, Equatable {
    public struct Item: Codable, Sendable, Equatable {
        public var id: String
        public var fireAt: Date
        public var title: String
        public var body: String
    }

    public var deviceToken: String
    /// "sandbox" for development builds, "production" for TestFlight and the App Store.
    public var environment: String
    public var timeZone: String
    public var paused: Bool
    public var quietStart: Int
    public var quietEnd: Int
    public var items: [Item]

    public static func make(
        for state: LifeState, deviceToken: String, environment: String, from now: Date, calendar: Calendar
    ) -> Self {
        let items = KoePlan.upcoming(for: state, from: now, days: 3, calendar: calendar)
            .filter(KoePlan.mayLeaveDevice)
            .map { Item(id: $0.id, fireAt: $0.fireAt, title: $0.isInterrupt ? "Interrupt" : "Koe", body: $0.text) }
        let policy = state.koe.policy
        return Self(
            deviceToken: deviceToken, environment: environment, timeZone: calendar.timeZone.identifier, paused: policy.paused,
            quietStart: policy.quietStart.hour, quietEnd: policy.quietEnd.hour, items: items
        )
    }
}
