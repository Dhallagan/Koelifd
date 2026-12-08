import Core
import DesignSystem
import LifeKit
import SwiftUI
import VoiceInput

/// The front door and the 1-Day Reset. Before onboarding it opens on the 60-second jump (spec 0003);
/// the full reset (morning excavation, daytime interrupts, evening plan) runs when started from
/// the coach as "go deeper", or from a reset already under way.
public struct ResetView: View {
    @Bindable private var store: LifeStore

    public init(store: LifeStore) {
        self.store = store
    }

    /// After onboarding: the reset's own phase (the coach opened it). Before: the front door,
    /// unless a reset is under way and hasn't been set aside for the jump.
    private var phase: ResetPhase? {
        store.state.hasStarted ? store.state.reset?.phase : store.state.resetPhaseBeforeOnboarding
    }

    public var body: some View {
        Group {
            switch phase {
            case nil, .done?:
                if store.state.hasStarted {
                    ResetIntroView(store: store)
                } else {
                    JumpView(store: store)
                }
            case .morning?:
                MorningView(store: store)
            case .day?:
                DayView(store: store)
            case .evening?:
                EveningView(store: store)
            }
        }
        .overlay(alignment: .topTrailing) {
            // A reset started before onboarding had no way out but its last screen. The coach's
            // cover adds its own "Later" after onboarding, so this shows only before it.
            if !store.state.hasStarted, phase != nil, phase != .done {
                Button("Quick start") { store.setResetAside() }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, Theme.Spacing.xl)
                    .padding(.top, Theme.Spacing.s)
                    .accessibilityHint(Text("Sets this reset aside with your answers and opens the 60-second start"))
                    .accessibilityIdentifier("reset.quickStart")
            }
        }
        .animation(.snappy, value: phase)
        .tint(Theme.Colors.accent)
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
            // The engraved well (App/Assets.xcassets/ResetHero, drawn by docs/design/art/vortex.js).
            // A fixed-height frame with the image as an overlay, so the fill never widens the
            // scroll content past the screen (which pushed the text off the left edge).
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 260)
                .overlay {
                    Image("ResetHero")
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                ListTitle("One honest day", symbol: "sun.horizon.fill", color: Theme.Colors.star)
                Text("""
                A morning of hard questions, a few interruptions while you go about your day, \
                and an evening where it becomes a plan. Then Koe checks in every day after.
                """)
                .font(.notes)
                .foregroundStyle(.secondary)
                .padding(.top, Theme.Spacing.s)
                ListHeading("Today")
                TodoRow(String(localized: "Morning: the life you refuse, then the one you want"), state: .open) {
                    Tag(String(localized: "About 45 min"), symbol: "sunrise")
                }
                TodoRow(String(localized: "Answer a few autopilot checks"), state: .open) {
                    Tag(String(localized: "During the day"), symbol: "bell")
                }
                ListHeading("This evening")
                TodoRow(String(localized: "Write your plan"), state: .open) {
                    Tag(String(localized: "Then Koe follows up"), symbol: "moon.fill", color: Theme.Colors.evening)
                }
                Label("Your answers are stored only on this iPhone.", systemImage: "lock")
                    .font(.meta)
                    .foregroundStyle(.secondary)
                    .padding(.top, Theme.Spacing.xl)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.xl)
        }
        .ignoresSafeArea(edges: .top)
        // At large text sizes the buttons are tall; a hard edge keeps the plan from showing through them.
        .scrollEdgeEffectStyle(.hard, for: .bottom)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Theme.Spacing.m) {
                Button { store.startReset() } label: {
                    Text("Start my reset").frame(maxWidth: .infinity)
                }
                .inkButton()
                .controlSize(.large)
                .accessibilityIdentifier("reset.start")
                Button("Skip, I already know my plan") { store.skipReset() }
                    .font(.subheadline)
                    .accessibilityIdentifier("reset.skip")
            }
            .padding()
            .background(Theme.Colors.ground.ignoresSafeArea(edges: .bottom))
        }
        .background(Theme.Colors.ground)
    }
}

/// Answer area in the Things notes style: plain text, no box.
struct AnswerField: View {
    let placeholder: String
    @Binding var text: String
    var identifier: String = "reset.answer"

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            // Talking is the easy way to answer hard questions: the words stream into the note.
            DictateButton(text: $text, id: identifier)
            TextField(placeholder, text: $text, axis: .vertical)
                .font(.body)
                .lineLimit(4...)
                .frame(minHeight: 120, alignment: .topLeading)
                .accessibilityIdentifier(identifier)
        }
    }
}

#Preview("Front door: the jump") {
    ResetView(store: .seeded(LifeState()))
}

#Preview("Intro, dark, large text") {
    ResetView(store: .seeded(LifeState()))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}

#Preview("Welcome, dark, large text") {
    WelcomeStep(start: {}, importFromAI: {}, skip: {})
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}

#Preview("Reset started before onboarding: Quick start") {
    ResetView(store: .seeded(LifeState(reset: ResetSession(startedAt: .now, morningIndex: 3))))
}
