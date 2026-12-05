import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Morning excavation: one question per screen. A dot pager and an ink heading carry where you are.
struct MorningView: View {
    let store: LifeStore

    private var index: Int {
        store.state.reset?.morningIndex ?? 0
    }

    private var prompt: Prompt {
        Prompts.morning[index]
    }

    private var isLast: Bool {
        index == Prompts.morning.count - 1
    }

    private var answer: Binding<String> {
        // Captured now, so a dictation result that lands after Next or Back still goes to the
        // question it was spoken for.
        let id = prompt.id
        return Binding(
            get: { store.state.reset?.answers[id] ?? "" },
            set: { store.setAnswer($0, for: id) }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Theme.Spacing.m) {
                    Text("Morning").font(.meta.weight(.semibold))
                    DotPager(index: index, count: Prompts.morning.count)
                }
                ListHeading(sectionTitle)
                Text(prompt.text)
                    .font(.question)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Theme.Spacing.l)
                    .accessibilityAddTraits(.isHeader)
                    .id(prompt.id)
                AnswerField(placeholder: prompt.placeholder, text: answer)
                    // A new field per prompt: moving on ends dictation (DictateButton cancels on
                    // disappear) instead of streaming the transcript into the next answer.
                    .id(prompt.id)
                    .padding(.top, Theme.Spacing.l)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Button("Back") { store.moveMorning(by: -1) }
                    .disabled(index == 0)
                    .accessibilityIdentifier("morning.back")
                Spacer()
                Button(isLast ? "Finish the morning" : "Next") {
                    if isLast {
                        store.finishMorning()
                    } else {
                        store.moveMorning(by: 1)
                    }
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .accessibilityIdentifier("morning.next")
            }
            .padding()
        }
        .background(Theme.Colors.ground)
        .sensoryFeedback(.selection, trigger: index)
    }

    private var sectionTitle: LocalizedStringKey {
        switch prompt.section {
        case .antiVision: "The life you refuse"
        case .vision: "The life you want"
        case .identity: "Who you're becoming"
        case .interrupt: "Autopilot check"
        }
    }
}

#Preview("Morning, first question") {
    MorningView(store: .preview(.morning))
}
