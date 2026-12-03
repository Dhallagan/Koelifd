import Core
import DesignSystem
import LifeKit
import SwiftUI

/// The day: schedule a few surprise autopilot checks, answer them as they arrive, then move to the evening.
struct DayView: View {
    @Bindable var store: LifeStore
    @State private var count = 4
    @State private var start = Calendar.current.date(bySettingHour: 10, minute: 0, second: 0, of: .now) ?? .now
    @State private var end = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now) ?? .now
    @State private var notificationsDenied = false

    private var session: ResetSession? { store.state.reset }
    private var answered: Int { session?.interruptAnswers.values.filter { !$0.isEmpty }.count ?? 0 }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if session?.interruptTimes.isEmpty ?? true {
                        Stepper("\(count) checks", value: $count, in: 1...5)
                        DatePicker("From", selection: $start, displayedComponents: .hourAndMinute)
                        DatePicker("Until", selection: $end, displayedComponents: .hourAndMinute)
                        Button("Schedule them") {
                            Task { notificationsDenied = !(await store.startDay(interrupts: count, from: start, to: end)) }
                        }
                        .accessibilityIdentifier("day.schedule")
                    } else {
                        ForEach(session?.interruptTimes ?? [], id: \.self) { time in
                            LabeledContent("Check") {
                                Text(time.formatted(date: .omitted, time: .shortened)).font(.index)
                            }
                        }
                    }
                } header: {
                    Text("Autopilot checks")
                } footer: {
                    Text(notificationsDenied
                        ? "Notifications are off, so answer these yourself whenever you catch yourself drifting."
                        : "Koelife taps you on the shoulder with one question. Answer honestly, then get back to it.")
                }
                Section("Questions · \(answered) of \(Prompts.interrupts.count)") {
                    ForEach(Prompts.interrupts) { prompt in
                        InterruptRow(prompt: prompt, answer: session?.interruptAnswers[prompt.id] ?? "") {
                            store.pendingInterruptID = prompt.id
                        }
                    }
                }
            }
            .navigationTitle("Catch your autopilot")
            .safeAreaInset(edge: .bottom) {
                Button { store.startEvening() } label: {
                    Text(answered == 0 ? "Skip to the evening" : "I'm ready for the evening").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .padding()
                .accessibilityIdentifier("day.evening")
            }
            .sheet(item: interruptBinding) { prompt in
                InterruptSheet(prompt: prompt, store: store)
            }
        }
    }

    private var interruptBinding: Binding<Prompt?> {
        Binding(
            get: { store.pendingInterruptID.flatMap(Prompts.prompt(id:)) },
            set: { store.pendingInterruptID = $0?.id }
        )
    }
}

struct InterruptRow: View {
    let prompt: Prompt
    let answer: String
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
                Image(systemName: answer.isEmpty ? StatusKind.open.symbol : StatusKind.kept.symbol)
                    .foregroundStyle(answer.isEmpty ? StatusKind.open.color : StatusKind.kept.color)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(prompt.text).font(.headline).foregroundStyle(.primary).multilineTextAlignment(.leading)
                    if !answer.isEmpty {
                        Text(answer).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
            }
        }
        .accessibilityHint(answer.isEmpty ? "Answer this question" : "Answered. Double tap to edit.")
    }
}

/// A plain system sheet: the time, the question, an answer.
struct InterruptSheet: View {
    let prompt: Prompt
    let store: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                Text(store.now.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute()))
                    .font(.system(.title, design: .monospaced).bold())
                Text("Autopilot check").font(.footnote).foregroundStyle(.secondary)
            }
            Text(prompt.text)
                .font(.question)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            AnswerField(placeholder: String(localized: "Your answer"), text: $text, minHeight: 140, identifier: "interrupt.answer")
            Spacer()
            Button {
                store.setInterruptAnswer(text, for: prompt.id)
                dismiss()
            } label: {
                Text("Save and get back to it").frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .accessibilityIdentifier("interrupt.save")
        }
        .padding(Theme.Spacing.xl)
        .tint(Theme.Colors.signal)
        .presentationDetents([.medium, .large])
        .onAppear { text = store.state.reset?.interruptAnswers[prompt.id] ?? "" }
        .onDisappear {
            // Dismissing by swipe keeps a draft.
            if !text.isEmpty { store.setInterruptAnswer(text, for: prompt.id) }
        }
    }
}

#Preview("Day") {
    DayView(store: .preview(.day))
}
