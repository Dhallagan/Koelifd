import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Two Futures: what you're working toward. The map of your jumps against autopilot, the life you
/// want and the one you refuse in your own words, and your reset answers. Private; no sharing.
public struct TwoFuturesView: View {
    private let store: LifeStore
    @State private var editingPath = false

    public init(store: LifeStore) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ListTitle("Two Futures", symbol: "star.fill", color: Theme.Colors.star)
                    Text("What you're working toward").font(.meta).foregroundStyle(.secondary)

                    TwoPathsSection(store: store)
                    if store.state.path == nil {
                        ListHeading("Your Path")
                        PathProjectRow(store: store, edit: { editingPath = true })
                    }

                    WorkingToward(store: store)
                    YourWords(store: store)
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.bottom, Theme.Spacing.xxl)
            }
            .background(Theme.Colors.ground)
            .tint(Theme.Colors.accent)
            .navigationDestination(for: PathRoute.self) { _ in PathDetailView(store: store, edit: { editingPath = true }) }
            .sheet(isPresented: $editingPath) {
                PathEditor(store: store, existing: store.state.path)
            }
        }
    }
}

/// What you're working toward, in your own words: the life you want and the one you refuse.
struct WorkingToward: View {
    let store: LifeStore

    var body: some View {
        let direction = store.state.direction
        ListHeading("New you")
        Text(headline(direction.vision, fallback: "Write the life you want in a reset."))
            .font(.notes)
            .padding(.top, Theme.Spacing.s)
        if !direction.identity.isEmpty {
            Label(AboutYouImport.brief(direction.identity), systemImage: "star")
                .font(.meta)
                .foregroundStyle(.secondary)
                .padding(.top, Theme.Spacing.xs)
        }
        ListHeading("Old you")
        Label {
            Text(headline(direction.antiVision, fallback: "Write the life you refuse in a reset."))
        } icon: {
            Image(systemName: "moon.fill").foregroundStyle(Theme.Colors.evening)
        }
        .font(.notes)
        .foregroundStyle(.secondary)
        .padding(.top, Theme.Spacing.s)
    }

    private func headline(_ text: String, fallback: LocalizedStringResource) -> String {
        // One short line: the full answer lives in the reset and the import, not on this screen.
        text.isEmpty ? String(localized: fallback) : AboutYouImport.brief(text)
    }
}

/// Your reset answers, folded away: the full words behind the one-liners above.
struct YourWords: View {
    let store: LifeStore

    private var answers: [(prompt: Prompt, answer: String)] {
        guard let reset = store.state.reset else { return [] }
        let all = reset.answers.merging(reset.interruptAnswers) { first, _ in first }
        return (Prompts.morning + Prompts.interrupts).compactMap { prompt in
            guard let answer = all[prompt.id]?.trimmingCharacters(in: .whitespacesAndNewlines), !answer.isEmpty else { return nil }
            return (prompt, answer)
        }
    }

    var body: some View {
        let answers = answers
        if !answers.isEmpty {
            ListHeading("Your words")
            DisclosureGroup {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    ForEach(answers, id: \.prompt.id) { entry in
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            Text(entry.prompt.text).font(.meta).foregroundStyle(.secondary)
                            Text(entry.answer).font(.notes)
                        }
                    }
                }
                .padding(.top, Theme.Spacing.m)
            } label: {
                Text("\(answers.count) answers from your reset").font(.notes)
            }
            .padding(.top, Theme.Spacing.s)
            .accessibilityIdentifier("futures.words")
        }
    }
}

#Preview("Two Futures") {
    TwoFuturesView(store: .preview())
}

#Preview("Two Futures, dark, large text") {
    TwoFuturesView(store: .preview())
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility1)
}

#Preview("Two Futures, nothing yet") {
    TwoFuturesView(store: .seeded({ var state = LifeState(); state.settings.onboardingDone = true; return state }()))
}
