import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Two Futures: what you're working toward. The map of your jumps against autopilot, the life you
/// want and the one you refuse in your own words, and your reset answers. Private; no sharing.
public struct TwoFuturesView: View {
    private let store: LifeStore
    @State private var editingPath = false
    /// The mock's page title: 25 pt bold, scaling with Dynamic Type like .title.
    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 25

    public init(store: LifeStore) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Two futures").font(.system(size: titleSize, weight: .bold)).accessibilityAddTraits(.isHeader)
                        Text("What you're working toward").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.top, Theme.Spacing.s)

                    TwoPathsSection(store: store, mapPath: { editingPath = true })
                        .padding(.top, Theme.Spacing.s)

                    WorkingToward(store: store)
                        .padding(.top, Theme.Spacing.m)
                    YourWords(store: store)

                    // Once mapped, the path's jumps live here, under what they lead to. Before that,
                    // "Map my path" sits on the sketch at the top.
                    if store.state.path != nil {
                        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                            Hairline()
                            SectionLabel("Your path")
                            PathProjectRow(store: store, edit: { editingPath = true })
                        }
                        .padding(.top, Theme.Spacing.l)
                    }
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.bottom, Theme.Spacing.xxl)
            }
            .background(Theme.Colors.ground)
            .statusBarBackground(Theme.Colors.ground)
            .tint(Theme.Colors.accent)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: PathRoute.self) { _ in PathDetailView(store: store, edit: { editingPath = true }) }
            .sheet(isPresented: $editingPath) {
                PathEditor(store: store, existing: store.state.path)
            }
        }
    }
}

/// "NEW YOU" in small caps over your own words, as in the mock.
struct SectionLabel: View {
    let title: LocalizedStringKey
    let marker: String?

    init(_ title: LocalizedStringKey, marker: String? = nil) {
        self.title = title
        self.marker = marker
    }

    var body: some View {
        HStack(spacing: 6) {
            if let marker {
                Image(systemName: marker).font(.system(size: 8, weight: .bold)).accessibilityHidden(true)
            }
            Text(title).textCase(.uppercase).tracking(0.8)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .accessibilityAddTraits(.isHeader)
    }
}

/// What you're working toward, in your own words: the life you want and the one you refuse.
struct WorkingToward: View {
    let store: LifeStore

    var body: some View {
        let direction = store.state.direction
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Hairline()
                SectionLabel("New you", marker: "circle.fill")
                Text(quote(direction.vision, fallback: "Write the life you want in a reset."))
                    .font(.headline)
                if !direction.identity.isEmpty {
                    Label {
                        Text(AboutYouImport.brief(Voice.firstPerson(direction.identity))).foregroundStyle(.secondary)
                    } icon: {
                        Image(systemName: "star.fill").foregroundStyle(Theme.Colors.accent)
                    }
                    .font(.subheadline)
                }
            }
            .accessibilityElement(children: .combine)
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Hairline()
                SectionLabel("Old you", marker: "circle")
                Text(quote(direction.antiVision, fallback: "Write the life you refuse in a reset."))
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func quote(_ text: String, fallback: LocalizedStringResource) -> String {
        // One short line, unquoted: it may be Koe's summary rather than your exact words. The full
        // answers live in Your words below.
        text.isEmpty ? String(localized: fallback) : AboutYouImport.brief(Voice.firstPerson(text))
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
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Hairline()
                SectionLabel("Your words")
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
                    Text("From your reset · \(answers.count) answers").font(.subheadline).foregroundStyle(.secondary)
                }
                .accessibilityIdentifier("futures.words")
            }
            .padding(.top, Theme.Spacing.l)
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
