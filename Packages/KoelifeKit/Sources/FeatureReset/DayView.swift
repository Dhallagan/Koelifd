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

    private var session: ResetSession? {
        store.state.reset
    }

    private var answered: Int {
        session?.interruptAnswers.values.filter { !$0.isEmpty }.count ?? 0
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ListTitle("Autopilot checks", symbol: "bell.fill", color: Theme.Colors.accent)
                Text(
                    notificationsDenied
                        ? "Notifications are off, so answer these yourself whenever you catch yourself drifting."
                        : "Koe taps you on the shoulder with one question. Answer honestly, then get back to it."
                )
                .font(.notes)
                .foregroundStyle(.secondary)
                .padding(.top, Theme.Spacing.s)
                if session?.interruptTimes.isEmpty ?? true {
                    ListHeading("When")
                    VStack(spacing: Theme.Spacing.s) {
                        Stepper("\(count) checks", value: $count, in: 1 ... 5)
                        DatePicker("From", selection: $start, displayedComponents: .hourAndMinute)
                        DatePicker("Until", selection: $end, displayedComponents: .hourAndMinute)
                        Button("Schedule them") {
                            Task { notificationsDenied = await !(store.startDay(interrupts: count, from: start, to: end)) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("day.schedule")
                    }
                    .padding(.top, Theme.Spacing.s)
                } else {
                    HStack(spacing: Theme.Spacing.s) {
                        ForEach(session?.interruptTimes ?? [], id: \.self) { time in
                            Tag(time.formatted(date: .omitted, time: .shortened), symbol: "bell")
                        }
                    }
                    .padding(.top, Theme.Spacing.m)
                }
                ListHeading("Questions") {
                    Text("\(answered) of \(Prompts.interrupts.count)").font(.meta).foregroundStyle(.secondary)
                }
                ForEach(Prompts.interrupts) { prompt in
                    let answer = session?.interruptAnswers[prompt.id] ?? ""
                    Button { store.pendingInterruptID = prompt.id } label: {
                        TodoRow(prompt.text, state: answer.isEmpty ? .open : .done) {
                            if !answer.isEmpty {
                                Text(answer).font(.meta).foregroundStyle(.secondary).lineLimit(2)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(answer.isEmpty ? "Answer this question" : "Answered. Double tap to edit.")
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.xxl)
        }
        .safeAreaInset(edge: .bottom) {
            Button { store.startEvening() } label: {
                Text(answered == 0 ? "Skip to the evening" : "I'm ready for the evening").frame(maxWidth: .infinity)
            }
            .inkButton()
            .controlSize(.large)
            .padding()
            .accessibilityIdentifier("day.evening")
        }
        .background(Theme.Colors.ground)
        .sheet(item: interruptBinding) { prompt in
            InterruptSheet(prompt: prompt, store: store)
        }
    }

    private var interruptBinding: Binding<Prompt?> {
        Binding(
            get: { store.pendingInterruptID.flatMap(Prompts.prompt(id:)) },
            set: { store.pendingInterruptID = $0?.id }
        )
    }
}

/// The interrupt, like an open to-do: the time, the question, a notes field.
struct InterruptSheet: View {
    let prompt: Prompt
    let store: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "bell.fill").foregroundStyle(Theme.Colors.accent)
                Text("Autopilot check · \(store.now.formatted(date: .omitted, time: .shortened))")
                    .font(.meta).foregroundStyle(.secondary)
            }
            Text(prompt.text)
                .font(.question)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            AnswerField(placeholder: String(localized: "Notes"), text: $text, identifier: "interrupt.answer")
            Spacer()
            Button {
                store.setInterruptAnswer(text, for: prompt.id)
                dismiss()
            } label: {
                Text("Save and get back to it").frame(maxWidth: .infinity)
            }
            .inkButton()
            .controlSize(.large)
            .accessibilityIdentifier("interrupt.save")
        }
        .padding(Theme.Spacing.xl)
        .tint(Theme.Colors.accent)
        .presentationDetents([.medium, .large])
        .onAppear { text = store.state.reset?.interruptAnswers[prompt.id] ?? "" }
        .onDisappear {
            // Dismissing by swipe keeps a draft.
            if !text.isEmpty {
                store.setInterruptAnswer(text, for: prompt.id)
            }
        }
    }
}

#Preview("Day") {
    DayView(store: .preview(.day))
}
