import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Morning excavation: one question per screen, anti-vision first, then vision, then identity.
struct MorningView: View {
    let store: LifeStore
    @FocusState private var focused: Bool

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
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                ProgressView(value: Double(index + 1), total: Double(Prompts.morning.count))
                    .tint(Theme.Colors.gold)
                    .accessibilityLabel("Question \(index + 1) of \(Prompts.morning.count)")
                Eyebrow(sectionTitle)
                Text(prompt.text)
                    .font(.display(.title))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .id(prompt.id)
                AnswerField(placeholder: prompt.placeholder, text: answer)
                    .focused($focused)
            }
            .padding(Theme.Spacing.xl)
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
                .tint(Theme.Colors.gold)
                .accessibilityIdentifier("morning.next")
            }
            .padding()
        }
        .background(background)
        .foregroundStyle(Theme.Colors.textOnInk)
        .sensoryFeedback(.selection, trigger: index)
    }

    private var sectionTitle: LocalizedStringKey {
        switch prompt.section {
        case .antiVision: "The life you refuse"
        case .vision: "The life you want"
        case .identity: "Who you're becoming"
        case .interrupt: "Interrupt"
        }
    }

    /// The ground shifts from ink to a warmer ink as you move from anti-vision to vision.
    private var background: Color {
        prompt.section == .antiVision ? Theme.Colors.ink : Color(red: 0.11, green: 0.1, blue: 0.09)
    }
}

#Preview("Morning, first question") {
    MorningView(store: .preview(.morning))
}
