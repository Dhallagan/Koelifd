import Foundation

/// The nightly consolidation ("dreaming"): reviews recent runs and curates memory, so Koe gets
/// better at reaching this person and forgets what's gone stale.
public enum KoeDreaming {
    /// Inferred memories not confirmed in this long are dropped. Corrections are kept.
    static let staleAfter: TimeInterval = 45 * 86400
    static let traceAge: TimeInterval = 30 * 86400
    static let memoryCap = 80

    public static func dream(_ state: inout LifeState, at now: Date, calendar: Calendar) {
        var koe = state.koe
        koe.lastDream = DayKey(now, calendar: calendar)
        koe.traces.removeAll { $0.at < now - traceAge }
        curateMemory(&koe, now: now)
        learnHours(&koe, calendar: calendar, now: now)
        backOffInterrupts(&koe, now: now)
        learnSlipPattern(&koe, from: state, now: now, calendar: calendar)
        koe.signalsSent = koe.signalsSent.filter { !isOld($0, now: now, calendar: calendar) }
        koe.approvals.removeAll { $0.answer != nil && $0.createdAt < now - traceAge }
        koe.rewrites = koe.rewrites.filter { key, _ in key.contains(DayKey(now, calendar: calendar).id) || !isOld(
            key,
            now: now,
            calendar: calendar
        ) }
        koe.cloudSafeRewrites.formIntersection(koe.rewrites.keys)
        koe.rewriteSources = koe.rewriteSources.filter { koe.rewrites[$0.key] != nil }
        state.koe = koe
    }

    /// Prunes stale inferred entries and caps the total, oldest unpinned first.
    static func curateMemory(_ koe: inout KoeAgentState, now: Date) {
        koe.memory.removeAll { entry in
            (entry.source == .discovery || entry.source == .outcome) && entry.confirmedAt < now - staleAfter
        }
        while koe.memory.count > memoryCap, let oldest = koe.memory.filter({ !$0.isPinned }).min(by: { $0.confirmedAt < $1.confirmedAt }) {
            koe.memory.removeAll { $0.id == oldest.id }
        }
    }

    /// Hours when proactive messages got a response, best first. Needs a few data points.
    static func learnHours(_ koe: inout KoeAgentState, calendar: Calendar, now: Date) {
        var engaged: [Int: Int] = [:]
        var total: [Int: Int] = [:]
        for trace in koe.traces {
            guard let sentAt = trace.sentAt, let outcome = trace.outcome else { continue }
            let hour = calendar.component(.hour, from: sentAt)
            total[hour, default: 0] += 1
            if outcome == .engaged {
                engaged[hour, default: 0] += 1
            }
        }
        let rated = total.filter { $0.value >= 2 }.map { hour, count in (hour, Double(engaged[hour] ?? 0) / Double(count)) }
        let best = rated.filter { $0.1 >= 0.5 }.sorted { $0.1 > $1.1 }.prefix(3).map(\.0).sorted()
        guard best != koe.preferredHours else { return }
        koe.preferredHours = best
        if !best.isEmpty {
            let hours = best.map { TimeOfDay(hour: $0).description }.joined(separator: ", ")
            koe.remember(
                "You answer most around \(hours). Interrupts lean toward those hours.",
                key: "learned.hours",
                scope: .agent,
                source: .outcome,
                at: now
            )
        }
    }

    /// Five ignored interrupts in a row: one fewer a day. Answering again restores them.
    static func backOffInterrupts(_ koe: inout KoeAgentState, now: Date) {
        let interrupts = koe.traces.filter { $0.kinds.contains("interrupt") && $0.outcome != nil }.suffix(5)
        if interrupts.count == 5, interrupts.allSatisfy({ $0.outcome == .ignored }), koe.interruptAdjustment > -2 {
            koe.interruptAdjustment -= 1
            setNote(&koe, .interrupts, "Fewer interrupts: the last 5 went unanswered")
            koe.remember(
                "The last 5 interrupts went unanswered, so I send one fewer a day.",
                key: "learned.interrupts",
                scope: .agent,
                source: .outcome,
                at: now
            )
        } else if koe.interruptAdjustment < 0, interrupts.suffix(2).allSatisfy({ $0.outcome == .engaged }), interrupts.count >= 2 {
            koe.interruptAdjustment += 1
            setNote(&koe, .interrupts, "")
            koe.remember(
                "You're answering interrupts again, so I'm back to sending more.",
                key: "learned.interrupts",
                scope: .agent,
                source: .outcome,
                at: now
            )
        }
    }

    /// The word that keeps showing up in "what got in the way" answers.
    static func learnSlipPattern(_ koe: inout KoeAgentState, from state: LifeState, now: Date, calendar: Calendar) {
        let since = DayKey(now, calendar: calendar).adding(days: -30, calendar: calendar)
        let notes = state.commitments.flatMap(\.history).filter { $0.day >= since && !$0.note.isBlank }.map(\.note)
        var counts: [String: Int] = [:]
        for note in notes {
            for word in GameRules.keywords(note) {
                counts[word, default: 0] += 1
            }
        }
        guard let best = counts.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }), best.value >= 3 else { return }
        koe.remember(
            "\(best.value) of your recent slips mention \"\(best.key)\".",
            key: "pattern.slip",
            scope: .user,
            source: .outcome,
            at: now
        )
    }

    private static func setNote(_ koe: inout KoeAgentState, _ check: HeartbeatItem.Check, _ note: String) {
        guard let index = koe.heartbeat.firstIndex(where: { $0.check == check }) else { return }
        koe.heartbeat[index].note = note
    }

    /// Keys that carry a date more than two weeks old.
    static func isOld(_ key: String, now: Date, calendar: Calendar) -> Bool {
        guard let match = key.range(of: #"\d{4}-\d{2}-\d{2}"#, options: .regularExpression) else { return false }
        return String(key[match]) < DayKey(now, calendar: calendar).adding(days: -14, calendar: calendar).id
    }
}
