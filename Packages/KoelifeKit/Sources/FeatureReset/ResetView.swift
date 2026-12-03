import Core
import DesignSystem
import LifeKit
import SwiftUI

/// The 1-Day Reset: morning excavation, daytime interrupts, evening plan.
/// Shown until the reset is finished (or skipped); then the app switches to the coach.
public struct ResetView: View {
    @Bindable private var store: LifeStore

    public init(store: LifeStore) {
        self.store = store
    }

    public var body: some View {
        Group {
            switch store.state.reset?.phase {
            case nil, .done?:
                ResetIntroView(store: store)
            case .morning?:
                MorningView(store: store)
            case .day?:
                DayView(store: store)
            case .evening?:
                EveningView(store: store)
            }
        }
        .animation(.snappy, value: store.state.reset?.phase)
        .tint(Theme.Colors.signal)
        .safeAreaInset(edge: .top) {
            if let error = store.saveError {
                InlineBanner(error) { store.retrySave() }.padding(.horizontal)
            }
        }
    }
}

// MARK: Intro

struct ResetIntroView: View {
    let store: LifeStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                Text("One honest day.")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("A morning of hard questions, a few interruptions while you go about your day, and an evening where it becomes a plan. Then Koelife checks in every day after.")
                    .foregroundStyle(.secondary)
                VStack(spacing: 0) {
                    StepRow(number: 1, title: "Morning", detail: "The life you refuse, then the one you want. About 45 minutes.")
                    Divider()
                    StepRow(number: 2, title: "Autopilot checks", detail: "A few surprise questions during the day.")
                    Divider()
                    StepRow(number: 3, title: "Evening plan", detail: "Who you're becoming, and what you'll do about it.")
                }
                Label("Everything stays on this iPhone.", systemImage: "lock")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.xxl)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Theme.Spacing.m) {
                Button { store.startReset() } label: {
                    Text("Start my reset").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .accessibilityIdentifier("reset.start")
                Button("Skip, I already know my plan") { store.skipReset() }
                    .font(.subheadline)
                    .accessibilityIdentifier("reset.skip")
            }
            .padding()
        }
        .background(Theme.Colors.ground)
    }
}

struct StepRow: View {
    let number: Int
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.l) {
            Text(String(format: "%02d", number)).font(.index).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Spacing.l)
        .accessibilityElement(children: .combine)
    }
}

/// A growing multi-line answer field.
struct AnswerField: View {
    let placeholder: String
    @Binding var text: String
    var minHeight: CGFloat = 180
    var identifier: String = "reset.answer"

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .lineLimit(6...)
            .padding(14)
            .frame(minHeight: minHeight, alignment: .topLeading)
            .background(Theme.Colors.surfaceRaised, in: .rect(cornerRadius: Theme.Radius.field, style: .continuous))
            .accessibilityIdentifier(identifier)
    }
}

#Preview("Intro") {
    ResetView(store: .seeded(LifeState()))
}

#Preview("Intro, dark, large text") {
    ResetView(store: .seeded(LifeState()))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}
