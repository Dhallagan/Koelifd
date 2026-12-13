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

        public init(id: String, fireAt: Date, title: String, body: String) {
            self.id = id
            self.fireAt = fireAt
            self.title = title
            self.body = body
        }
    }

    public var deviceToken: String
    /// "sandbox" for development builds, "production" for TestFlight and the App Store.
    public var environment: String
    public var timeZone: String
    public var paused: Bool
    public var quietStart: Int
    public var quietEnd: Int
    public var items: [Item]

    public init(
        deviceToken: String, environment: String, timeZone: String, paused: Bool, quietStart: Int, quietEnd: Int, items: [Item]
    ) {
        self.deviceToken = deviceToken
        self.environment = environment
        self.timeZone = timeZone
        self.paused = paused
        self.quietStart = quietStart
        self.quietEnd = quietEnd
        self.items = items
    }

    /// How late the server still sends a message (matches `dueItems` in `server/lib/device.ts`).
    public static let deliveryWindow: TimeInterval = 2 * 3600

    /// `previous` is the last snapshot the server accepted: its items that came due in the last
    /// two hours are kept even if the phone already showed them in the thread, because only the
    /// server can put them on the lock screen (it never sends an item twice).
    public static func make(
        for state: LifeState, deviceToken: String, environment: String, from now: Date, calendar: Calendar,
        keeping previous: Self? = nil
    ) -> Self {
        // On-device rewrites may draw on memory: the server gets fixed wording instead.
        var shared = state
        shared.koe.rewrites = state.koe.rewrites.filter { state.koe.cloudSafeRewrites.contains($0.key) }
        let upcoming = KoePlan.upcoming(for: shared, from: now, days: 3, calendar: calendar)
            .filter(KoePlan.mayLeaveDevice)
            .map { Item(id: $0.id, fireAt: $0.fireAt, title: $0.isInterrupt ? "Interrupt" : "Koe", body: $0.text) }
        // Kept only while Koe would still send it: a turned-off check, a removed rule or a
        // replaced boss fight takes its alert back off the server.
        let today = DayKey(now, calendar: calendar)
        let still = Set(
            [today.adding(days: -1, calendar: calendar), today]
                .flatMap { KoeClock.schedules(for: $0, in: state, calendar: calendar) }
                .filter(KoePlan.mayLeaveDevice)
                .map(\.id)
        )
        let pending = state.koe.policy.paused ? [] : (previous?.items ?? []).filter {
            $0.fireAt <= now && $0.fireAt > now - deliveryWindow && (still.contains($0.id) || silenceStillDue($0, in: state))
        }
        let items = pending.filter { item in !upcoming.contains { $0.id == item.id } } + upcoming
        let policy = state.koe.policy
        return Self(
            deviceToken: deviceToken, environment: environment, timeZone: calendar.timeZone.identifier, paused: policy.paused,
            quietStart: policy.quietStart.hour, quietEnd: policy.quietEnd.hour, items: items
        )
    }

    /// Delivering a silence check to the thread marks it sent, so `KoeClock` stops listing it; it
    /// is still due on the lock screen unless the check was turned off or the person came back.
    static func silenceStillDue(_ item: Item, in state: LifeState) -> Bool {
        item.id.hasPrefix("silence-") && state.koe.isEnabled(.silence) && state.koe.delivered.contains(item.id)
            && (state.koe.lastUserActivity ?? .distantPast) < item.fireAt
    }
}
