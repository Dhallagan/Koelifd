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
                    progress: 1, question: Prompts.blockers,
                    text: Binding(get: { store.state.reset?.blockers ?? "" }, set: { store.setBlockers($0) }),
                    next: { step = .compression }
                )
            case .compression:
                WritingStep(
                    progress: 2, question: Prompts.compression,
                    text: Binding(get: { store.state.reset?.compression ?? "" }, set: { store.setCompression($0) }),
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
    let progress: Int
    let question: String
    @Binding var text: String
    let next: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Theme.Spacing.s) {
                    ProgressPie(Double(progress) / 3, color: Theme.Colors.evening)
                    Text("Evening · \(progress) of 3").font(.meta).foregroundStyle(.secondary)
                }
                Text(question).font(.question).padding(.top, Theme.Spacing.xl).accessibilityAddTraits(.isHeader)
                AnswerField(placeholder: String(localized: "Notes. Only you will read this."), text: $text)
                    .padding(.top, Theme.Spacing.l)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.xxl)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Spacer()
                Button("Next", action: next)
                    .inkButton()
                    .controlSize(.large)
                    .accessibilityIdentifier("evening.next")
            }
            .padding()
        }
        .background(Theme.Colors.ground)
    }
}

/// "Your plan", laid out like a new Things project: title, notes, then the to-dos Koe will follow up.
struct PlanFormView: View {
    let store: LifeStore
    @State private var notice: String?

    private var plan: PlanDraft {
        store.state.reset?.plan ?? PlanDraft()
    }

    /// How much of the plan is written, for the title's pie.
    private var completeness: Double {
        let parts = [!plan.identity.isEmpty, !plan.yearGoal.isEmpty, !plan.monthFocus.isEmpty, !plan.filledCommitments.isEmpty]
        return Double(parts.filter(\.self).count) / Double(parts.count)
    }

    private func field(_ keyPath: WritableKeyPath<PlanDraft, String>) -> Binding<String> {
        Binding(get: { plan[keyPath: keyPath] }, set: { value in store.updatePlan { $0[keyPath: keyPath] = value } })
    }

    private func commitment(_ index: Int) -> Binding<String> {
        Binding(
            get: { index < plan.commitments.count ? plan.commitments[index] : "" },
            set: { value in store.updatePlan {
                if index < $0.commitments.count {
                    $0.commitments[index] = value
                }
            } }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Theme.Spacing.s) {
                    ProgressPie(completeness, size: 24)
                    Text("Your plan").font(.listTitle).accessibilityAddTraits(.isHeader)
                    Spacer()
                    if store.aiAvailable, store.state.settings.aiHelpEnabled {
                        Button {
                            Task { notice = await store.suggestPlan() }
                        } label: {
                            Label(store.isThinking ? "Reading…" : "Help me write it", systemImage: "sparkles").font(.subheadline)
                        }
                        .disabled(store.isThinking)
                        .accessibilityIdentifier("plan.suggest")
                    }
                }
                if let notice {
                    Text(notice).font(.meta).foregroundStyle(.secondary).padding(.top, Theme.Spacing.s)
                }
                PlanField(
                    symbol: "star.fill",
                    color: Theme.Colors.star,
                    label: "I am…",
                    placeholder: "a writer who ships every week",
                    text: field(\.identity)
                )
                .accessibilityIdentifier("plan.identity")
                PlanField(
                    symbol: "flag.fill",
                    color: Theme.Colors.deadline,
                    label: "This year",
                    placeholder: "One goal for the year",
                    text: field(\.yearGoal)
                )
                .accessibilityIdentifier("plan.year")
                PlanField(
                    symbol: "calendar", color: Theme.Colors.accent, label: "This month",
                    placeholder: "One project that moves you toward it", text: field(\.monthFocus)
                )
                .accessibilityIdentifier("plan.month")
                ListHeading("Koe will check in on")
                ForEach(plan.commitments.indices, id: \.self) { index in
                    // An empty vertical TextField has no text baseline, so align tops and nudge the box
                    // down to the first line's middle.
                    HStack(alignment: .top, spacing: Theme.Spacing.m) {
                        Checkbox(.open).padding(.top, 1)
                        TextField("e.g. Write 500 words every day at 9am", text: commitment(index), axis: .vertical)
                            .accessibilityIdentifier("plan.commitment.\(index)")
                    }
                    .padding(.vertical, Theme.Spacing.s)
                    .contextMenu {
                        Button("Delete", systemImage: "trash", role: .destructive) { store.updatePlan { $0.commitments.remove(at: index) } }
                    }
                }
                if plan.commitments.count < PlanDraft.maxCommitments {
                    Button("New commitment", systemImage: "plus") { store.updatePlan { $0.commitments.append("") } }
                        .font(.subheadline)
                        .padding(.vertical, Theme.Spacing.s)
                }
                Text(
                    plan.isReady
                        ? "Say when, like \"every weekday at 7am\" or \"by Friday\". Koe asks at that time."
                        : "Still needed:\n\(plan.missing.map { "• \($0)" }.joined(separator: "\n"))"
                )
                .font(.meta)
                .foregroundStyle(.secondary)
                .padding(.top, Theme.Spacing.s)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.xxl)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            Button { store.finishReset() } label: {
                Text("Start following up").frame(maxWidth: .infinity)
            }
            .inkButton()
            .controlSize(.large)
            .disabled(!plan.isReady)
            .padding()
            .accessibilityIdentifier("plan.finish")
        }
        .background(Theme.Colors.ground)
    }
}

/// A labelled field with a colored icon, like Things' When / Deadline rows.
struct PlanField: View {
    let symbol: String
    let color: Color
    let label: LocalizedStringKey
    let placeholder: LocalizedStringKey
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Label { Text(label) } icon: { Image(systemName: symbol).foregroundStyle(color) }
                .font(.meta.weight(.semibold))
                .foregroundStyle(.secondary)
            TextField(placeholder, text: $text, axis: .vertical)
                .font(.body)
        }
        .padding(.top, Theme.Spacing.l)
    }
}

#Preview("Plan, filled") {
    PlanFormView(store: .preview(.evening))
}
