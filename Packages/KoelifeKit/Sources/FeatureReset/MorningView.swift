import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Morning excavation: one question per screen, anti-vision first, then vision, then identity.
/// Plain ground; the section change is carried by the label, not by color.
struct MorningView: View {
    let store: LifeStore

    private var index: Int { store.state.reset?.morningIndex ?? 0 }
    private var prompt: Prompt { Prompts.morning[index] }
    private var isLast: Bool { index == Prompts.morning.count - 1 }

    private var answer: Binding<String> {
        Binding(
            get: { store.state.reset?.answers[prompt.id] ?? "" },
            set: { store.setAnswer($0, for: prompt.id) }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                ProgressView(value: Double(index + 1), total: Double(Prompts.morning.count))
                    .accessibilityHidden(true)
                Text("Morning · \(Text("\(index + 1) of \(Prompts.morning.count)").font(.index))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                SectionLabel(sectionTitle)
                    .padding(.top, Theme.Spacing.s)
                Text(prompt.text)
                    .font(.question)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .id(prompt.id)
                AnswerField(placeholder: prompt.placeholder, text: answer)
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
                    if isLast { store.finishMorning() } else { store.moveMorning(by: 1) }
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
