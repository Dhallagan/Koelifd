import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Koe, the persistent agent: the game it steers by, when it may reach out, what it remembers,
/// and what it has done. Opened from the coach's toolbar.
struct KoeAgentSheet: View {
    let store: LifeStore
    @Environment(\.dismiss) private var dismiss

    private var koe: KoeAgentState {
        store.state.koe
    }

    var body: some View {
        NavigationStack {
            Form {
                statusSection
                KoeGameSection(store: store)
                KoeRulesSection(store: store)
                reachSection
                checklistSection
                KoeMemorySection(store: store)
                activitySection
            }
            .navigationTitle("Koe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    // MARK: Sections

    private var statusSection: some View {
        Section {
            Toggle("Koe reaches out first", isOn: Binding(get: { !koe.policy.paused }, set: { store.setKoePaused(!$0) }))
                .accessibilityIdentifier("koe.running")
            LabeledContent("Delivery", value: deliveryLabel)
            if store.agent.canUseClaude {
                Toggle("Claude writes Koe's messages", isOn: Binding(get: { koe.policy.claudeWrites }, set: { store.setClaudeWrites($0) }))
            }
        } footer: {
            Text(statusFooter)
        }
    }

    private var deliveryLabel: String {
        switch store.agent.cloudStatus {
        case .off: String(localized: "On this iPhone")
        case .waitingForPush: String(localized: "Waiting for push")
        case .synced: String(localized: "Koe's server")
        case .failed: String(localized: "On this iPhone (server unreachable)")
        }
    }

    private var statusFooter: String {
        if koe.policy.paused {
            return String(localized: "Paused: Koe sends nothing on its own. Check-ins you set up still come.")
        }
        var text = String(localized: "Koe runs in the background, texts first and backs off when you ignore it.")
        if koe.policy.claudeWrites {
            text += " " +
                String(localized: "Claude sees only your identity, vision and anti-vision lines, year mission, boss fight and the draft.")
        }
        return text
    }

    private var reachSection: some View {
        Section {
            Stepper("Interrupts a day: \(koe.policy.interruptsPerDay)", value: Binding(
                get: { koe.policy.interruptsPerDay }, set: { store.setInterruptsPerDay($0) }
            ), in: 0 ... 3)
            Stepper("Most messages a day: \(koe.policy.dailyBudget)", value: Binding(
                get: { koe.policy.dailyBudget }, set: { store.setDailyBudget($0) }
            ), in: 1 ... 8)
            Stepper("Quiet from \(koe.policy.quietStart.description)", value: Binding(
                get: { koe.policy.quietStart.hour }, set: { store.setQuietHours(start: $0, end: koe.policy.quietEnd.hour) }
            ), in: 18 ... 23)
            Stepper("Quiet until \(koe.policy.quietEnd.description)", value: Binding(
                get: { koe.policy.quietEnd.hour }, set: { store.setQuietHours(start: koe.policy.quietStart.hour, end: $0) }
            ), in: 4 ... 11)
        } header: {
            Text("When Koe may reach out")
        } footer: {
            Text("Check-ins you set up don't count toward the limit.")
        }
    }

    private var checklistSection: some View {
        Section("What Koe watches") {
            ForEach(koe.heartbeat) { item in
                Toggle(isOn: Binding(get: { item.enabled }, set: { store.setCheck(item.check, enabled: $0) })) {
                    VStack(alignment: .leading) {
                        Text(item.label)
                        if !item.note.isEmpty {
                            Text(item.note).font(.meta).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var activitySection: some View {
        Section("What Koe did") {
            let traces = koe.traces.suffix(25).reversed()
            if traces.isEmpty {
                Text("Nothing yet.").foregroundStyle(.secondary)
            }
            ForEach(Array(traces)) { trace in
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    HStack {
                        Text(trace.at, format: .dateTime.weekday().hour().minute()).font(.meta.weight(.semibold))
                        Spacer()
                        if let outcome = trace.outcome {
                            Text(outcome == .engaged ? "Answered" : "Ignored").font(.meta).foregroundStyle(.secondary)
                        }
                    }
                    ForEach(trace.steps, id: \.self) { step in
                        Text(step).font(.meta)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

#Preview {
    KoeAgentSheet(store: .preview())
}
