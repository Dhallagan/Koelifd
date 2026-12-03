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
                    label: "Evening · 1 of 3", question: Prompts.blockers,
                    text: Binding(get: { store.state.reset?.blockers ?? "" }, set: store.setBlockers),
                    next: { step = .compression }
                )
            case .compression:
                WritingStep(
                    label: "Evening · 2 of 3", question: Prompts.compression,
                    text: Binding(get: { store.state.reset?.compression ?? "" }, set: store.setCompression),
                    next: { step = .plan }
                )
            case .plan:
                PlanFormView(store: store)
            }
        }
        .animation(.snappy, value: step)
    }
}

struct WritingStep: View {
    let label: LocalizedStringKey
    let question: String
    @Binding var text: String
    let next: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                Text(label).font(.footnote).foregroundStyle(.secondary)
                Text(question).font(.question).accessibilityAddTraits(.isHeader)
                AnswerField(placeholder: String(localized: "Write freely. Only you will read this."), text: $text)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.xxl)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Spacer()
                Button("Next", action: next)
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("evening.next")
            }
            .padding()
        }
        .background(Theme.Colors.ground)
    }
}

/// "Your plan": a native inset-grouped form.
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
        NavigationStack {
            Form {
                if let notice {
                    Section { Text(notice).font(.footnote).foregroundStyle(.secondary) }
                }
                Section("I am…") {
                    TextField("a writer who ships every week", text: field(\.identity), axis: .vertical)
                        .font(.userWords)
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
                        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
                            Text("\(index + 1)").font(.index).foregroundStyle(.secondary).accessibilityHidden(true)
                            TextField("e.g. Write 500 words every day at 9am", text: commitment(index))
                                .accessibilityIdentifier("plan.commitment.\(index)")
                        }
                    }
                    .onDelete { offsets in store.updatePlan { $0.commitments.remove(atOffsets: offsets) } }
                    if plan.commitments.count < PlanDraft.maxCommitments {
                        Button("Add another", systemImage: "plus") { store.updatePlan { $0.commitments.append("") } }
                    }
                } header: {
                    Text("Koelife will check in on")
                } footer: {
                    Text(plan.isReady
                        ? "Say when, like \"every weekday at 7am\" or \"by Friday\". Koe asks at that time."
                        : "Still needed: \(plan.missing.formatted(.list(type: .and)))")
                }
            }
            .navigationTitle("Your plan")
            .toolbar {
                if store.aiAvailable && store.state.settings.aiHelpEnabled {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Task { notice = await store.suggestPlan() }
                        } label: {
                            Label(store.isThinking ? "Reading your day…" : "Help me write it", systemImage: "sparkles")
                                .labelStyle(.titleAndIcon)
                        }
                        .disabled(store.isThinking)
                        .accessibilityIdentifier("plan.suggest")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button { store.finishReset() } label: {
                    Text("Start following up").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(!plan.isReady)
                .padding()
                .accessibilityIdentifier("plan.finish")
            }
        }
    }
}

#Preview("Plan, filled") {
    PlanFormView(store: .preview(.evening))
}
