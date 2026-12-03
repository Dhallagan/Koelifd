import Core
import DesignSystem
import LifeKit
import SwiftUI

/// The day: schedule a few surprise interrupts, answer them as they arrive, then move to the evening.
struct DayView: View {
    @Bindable var store: LifeStore
    @State private var count = 4
    @State private var start = Calendar.current.date(bySettingHour: 10, minute: 0, second: 0, of: .now) ?? .now
    @State private var end = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now) ?? .now
    @State private var notificationsDenied = false

    private var session: ResetSession? { store.state.reset }
    private var answered: Int { session?.interruptAnswers.values.filter { !$0.isEmpty }.count ?? 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                Eyebrow("Step 2 of 3")
                Text("Catch your autopilot.")
                    .font(.display(.largeTitle))
                    .accessibilityAddTraits(.isHeader)
                if session?.interruptTimes.isEmpty ?? true {
                    schedule
                } else {
                    Text("Koelife will tap you on the shoulder \(session?.interruptTimes.count ?? 0) times today. Answer honestly, then get back to it.")
                        .foregroundStyle(Theme.Colors.mutedOnInk)
                }
                if notificationsDenied {
                    Text("Notifications are off, so come back and answer these yourself whenever you catch yourself drifting.")
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.gold)
                }
                VStack(spacing: Theme.Spacing.m) {
                    ForEach(Prompts.interrupts) { prompt in
                        InterruptRow(prompt: prompt, answer: session?.interruptAnswers[prompt.id] ?? "") {
                            store.pendingInterruptID = prompt.id
                        }
                    }
                }
            }
            .padding(Theme.Spacing.xl)
        }
        .safeAreaInset(edge: .bottom) {
            Button(answered == 0 ? "Skip to the evening" : "I'm ready for the evening") { store.startEvening() }
                .buttonStyle(.glassProminent)
                .tint(Theme.Colors.gold)
                .controlSize(.large)
                .padding()
                .accessibilityIdentifier("day.evening")
        }
        .background(Theme.Colors.ink)
        .foregroundStyle(Theme.Colors.textOnInk)
        .sheet(item: interruptBinding) { prompt in
            InterruptSheet(prompt: prompt, store: store)
        }
    }

    private var schedule: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Stepper("\(count) interrupts", value: $count, in: 1...5)
            DatePicker("From", selection: $start, displayedComponents: .hourAndMinute)
            DatePicker("Until", selection: $end, displayedComponents: .hourAndMinute)
            Button("Schedule them") {
                Task { notificationsDenied = !(await store.startDay(interrupts: count, from: start, to: end)) }
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier("day.schedule")
        }
        .padding(Theme.Spacing.l)
        .background(Theme.Colors.inkRaised, in: .rect(cornerRadius: Theme.Radius.card))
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
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                Image(systemName: answer.isEmpty ? "circle" : "checkmark.circle.fill")
                    .foregroundStyle(Theme.Colors.gold)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(prompt.text).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                    if !answer.isEmpty {
                        Text(answer).font(.footnote).foregroundStyle(Theme.Colors.mutedOnInk).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(Theme.Spacing.l)
            .background(Theme.Colors.inkRaised, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityHint(answer.isEmpty ? "Answer this question" : "Answered. Double tap to edit.")
    }
}

/// The gold full-screen question that breaks the scroll.
struct InterruptSheet: View {
    let prompt: Prompt
    let store: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            Text("\(store.now.formatted(date: .omitted, time: .shortened)) · Interrupt")
                .font(.footnote.weight(.semibold))
                .tracking(1)
                .textCase(.uppercase)
            Text(prompt.text)
                .font(.display(.largeTitle))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            TextField("Your answer", text: $text, axis: .vertical)
                .lineLimit(5...)
                .padding(Theme.Spacing.l)
                .background(.white.opacity(0.55), in: .rect(cornerRadius: 16))
                .accessibilityIdentifier("interrupt.answer")
            Spacer()
            Button {
                store.setInterruptAnswer(text, for: prompt.id)
                dismiss()
            } label: {
                Text("Save and get back to it").frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.Colors.paperInk)
            .controlSize(.large)
            .accessibilityIdentifier("interrupt.save")
        }
        .padding(Theme.Spacing.xl)
        .foregroundStyle(Theme.Colors.paperInk)
        .presentationBackground(Theme.Colors.gold)
        .onAppear { text = store.state.reset?.interruptAnswers[prompt.id] ?? "" }
    }
}

#Preview("Day") {
    DayView(store: .preview(.day))
}
