import Core
import DesignSystem
import LifeKit
import SwiftUI

/// The evening: name the blockers, compress it into a sentence, then write the plan the coach holds you to.
struct EveningView: View {
    let store: LifeStore
    @State private var step: Step = .blockers

    enum Step: Int, CaseIterable { case blockers, compression, plan }

    var body: some View {
        Group {
            switch step {
            case .blockers:
                WritingStep(
                    eyebrow: "Evening · 1 of 3", question: Prompts.blockers,
                    text: Binding(get: { store.state.reset?.blockers ?? "" }, set: store.setBlockers),
                    next: { step = .compression }
                )
            case .compression:
                WritingStep(
                    eyebrow: "Evening · 2 of 3", question: Prompts.compression,
                    text: Binding(get: { store.state.reset?.compression ?? "" }, set: store.setCompression),
                    next: { step = .plan }
                )
            case .plan:
                PlanFormView(store: store)
            }
        }
        .animation(.smooth, value: step)
    }
}

struct WritingStep: View {
    let eyebrow: LocalizedStringKey
    let question: String
    @Binding var text: String
    let next: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                Eyebrow(eyebrow)
                Text(question).font(.display(.title)).accessibilityAddTraits(.isHeader)
                AnswerField(placeholder: String(localized: "Write freely. Only you will read this."), text: $text)
            }
            .padding(Theme.Spacing.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            Button("Next", action: next)
                .buttonStyle(.glassProminent)
                .tint(Theme.Colors.gold)
                .controlSize(.large)
                .padding()
                .accessibilityIdentifier("evening.next")
        }
        .background(Theme.Colors.ink)
        .foregroundStyle(Theme.Colors.textOnInk)
    }
}

/// "Your plan" on paper: identity, year goal, month focus, and up to five commitments.
struct PlanFormView: View {
    let store: LifeStore
    @State private var notice: String?

    private var plan: PlanDraft { store.state.reset?.plan ?? PlanDraft() }

    private func field(_ keyPath: WritableKeyPath<PlanDraft, String>) -> Binding<String> {
        Binding(get: { plan[keyPath: keyPath] }, set: { value in store.updatePlan { $0[keyPath: keyPath] = value } })
    }

    private func commitment(_ index: Int) -> Binding<String> {
        Binding(
            get: { index < plan.commitments.count ? plan.commitments[index] : "" },
            set: { value in store.updatePlan { if index < $0.commitments.count { $0.commitments[index] = value } } }
        )
    }

    var body: some View {
        Form {
            Section {
                Text("Your plan").font(.display(.largeTitle)).accessibilityAddTraits(.isHeader)
                    .listRowBackground(Color.clear)
                if store.aiAvailable && store.state.settings.aiHelpEnabled {
                    Button {
                        Task { notice = await store.suggestPlan() }
                    } label: {
                        Label(store.isThinking ? "Reading your day…" : "Help me write it", systemImage: "sparkles")
                    }
                    .disabled(store.isThinking)
                    .accessibilityIdentifier("plan.suggest")
                }
                if let notice { Text(notice).font(.footnote).foregroundStyle(Theme.Colors.paperMuted) }
            }
            Section("I am…") {
                TextField("I am a writer who ships", text: field(\.identity), axis: .vertical)
                    .font(.display(.title3).italic())
                    .accessibilityIdentifier("plan.identity")
            }
            Section("This year") {
                TextField("One goal for the year", text: field(\.yearGoal), axis: .vertical)
                    .accessibilityIdentifier("plan.year")
            }
            Section("This month") {
                TextField("One project that moves you toward it", text: field(\.monthFocus), axis: .vertical)
                    .accessibilityIdentifier("plan.month")
            }
            Section {
                ForEach(plan.commitments.indices, id: \.self) { index in
                    TextField("e.g. Write 500 words every day at 9am", text: commitment(index))
                        .accessibilityIdentifier("plan.commitment.\(index)")
                }
                .onDelete { offsets in store.updatePlan { $0.commitments.remove(atOffsets: offsets) } }
                if plan.commitments.count < PlanDraft.maxCommitments {
                    Button("Add another") { store.updatePlan { $0.commitments.append("") } }
                }
            } header: {
                Text("Koelife will check in on")
            } footer: {
                Text("Say when, like \"every weekday at 7am\" or \"by Friday\". It asks at that time.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.Colors.paper)
        .foregroundStyle(Theme.Colors.paperInk)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                if !plan.isReady {
                    Text("Still needed: \(plan.missing.formatted(.list(type: .and)))")
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.paperMuted)
                }
                Button("Start following up") { store.finishReset() }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.Colors.paperInk)
                    .controlSize(.large)
                    .disabled(!plan.isReady)
                    .accessibilityIdentifier("plan.finish")
            }
            .padding()
        }
    }
}

#Preview("Plan, filled") {
    PlanFormView(store: .preview(.evening))
}
