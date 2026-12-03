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
        .animation(.smooth, value: store.state.reset?.phase)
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
                Eyebrow("Your reset · \(store.now.formatted(.dateTime.weekday(.wide)))")
                Text("One honest day.")
                    .font(.display(.largeTitle))
                    .accessibilityAddTraits(.isHeader)
                Text("A morning of hard questions, a few interruptions while you go about your day, and an evening where it becomes a plan. Then Koelife checks in every day after.")
                    .font(.body)
                    .foregroundStyle(Theme.Colors.mutedOnInk)
                VStack(spacing: 0) {
                    StepRow(number: 1, title: "Morning excavation", detail: "The life you refuse, then the one you want. About 45 minutes.")
                    Divider().overlay(Theme.Colors.inkRaised)
                    StepRow(number: 2, title: "Autopilot interrupts", detail: "A few surprise questions during the day.")
                    Divider().overlay(Theme.Colors.inkRaised)
                    StepRow(number: 3, title: "Evening: build your plan", detail: "Who you're becoming, and what you'll do about it.")
                }
                Text("Everything stays on this iPhone.")
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.mutedOnInk)
            }
            .padding(Theme.Spacing.xl)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Theme.Spacing.m) {
                Button("Start my reset") { store.startReset() }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.Colors.gold)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("reset.start")
                Button("Skip, I already know my plan") { store.skipReset() }
                    .font(.subheadline)
                    .accessibilityIdentifier("reset.skip")
            }
            .padding()
        }
        .background(Theme.Colors.ink)
        .foregroundStyle(Theme.Colors.textOnInk)
    }
}

struct StepRow: View {
    let number: Int
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var state: StepState = .upcoming

    enum StepState { case done, current, upcoming }

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.l) {
            ZStack {
                Circle().fill(state == .done ? Theme.Colors.gold : .clear)
                Circle().strokeBorder(state == .upcoming ? Theme.Colors.mutedOnInk : Theme.Colors.gold, lineWidth: 2)
                Text("\(number)").font(.footnote.bold())
                    .foregroundStyle(state == .done ? Theme.Colors.ink : Theme.Colors.gold)
            }
            .frame(width: 28, height: 28)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.footnote).foregroundStyle(Theme.Colors.mutedOnInk)
            }
        }
        .padding(.vertical, Theme.Spacing.l)
        .accessibilityElement(children: .combine)
    }
}

/// A multi-line answer field on ink.
struct AnswerField: View {
    let placeholder: String
    @Binding var text: String
    var minHeight: CGFloat = 180
    var identifier: String = "reset.answer"

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .lineLimit(6...)
            .font(.body)
            .padding(Theme.Spacing.l)
            .frame(minHeight: minHeight, alignment: .topLeading)
            .background(Theme.Colors.inkRaised, in: .rect(cornerRadius: 16))
            .accessibilityIdentifier(identifier)
    }
}

#Preview("Intro") {
    ResetView(store: .preview())
}
