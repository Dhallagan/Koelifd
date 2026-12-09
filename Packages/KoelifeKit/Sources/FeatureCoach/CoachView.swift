import Core
import DesignSystem
import LifeKit
import SwiftUI
import VoiceInput

/// The coach: one conversation that texts first, remembers what you said you'd do,
/// and asks "Did you…?" with Done / Tomorrow / Drop.
public struct CoachView: View {
    @Bindable private var store: LifeStore
    private let openPath: () -> Void
    @State private var draft = ""
    @State private var showingCommitments = false
    @State private var showingAgent = false
    @State private var showingBrainDump = false
    @State private var shownCount = Self.page
    private static let page = 120
    @Environment(\.dictation) private var dictation
    @FocusState private var inputFocused: Bool

    public init(store: LifeStore, openPath: @escaping () -> Void = {}) {
        self.store = store
        self.openPath = openPath
    }

    public var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    // A plain stack (the thread is windowed below), so every bubble stays loaded
                    // and keeps its frame while text sizes change.
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        if store.state.thread.isEmpty {
                            EmptyThread()
                        }
                        if hiddenCount > 0 {
                            Button("Show earlier") { shownCount += Self.page }
                                .font(.subheadline)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .accessibilityIdentifier("coach.earlier")
                        }
                        ForEach(visibleThread, id: \.element.id) { index, message in
                            if showsTimestamp(at: index) {
                                Timestamp(date: message.at)
                            }
                            MessageView(message: message, store: store, openPath: openPath)
                                .id(message.id)
                        }
                        if showsDeeperCard {
                            DeeperCard(inProgress: store.deepResetInProgress) { store.openDeepReset() }
                                .padding(.top, Theme.Spacing.s)
                        }
                        // While Koe reads, the tile shows it working; when it's waiting, the header says so.
                        if store.isThinking {
                            StatusRow(.reading).id("status").padding(.top, Theme.Spacing.s)
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.m)
                    .padding(.bottom, Theme.Spacing.m)
                    .animation(.snappy, value: store.isThinking)
                }
                .defaultScrollAnchor(.bottom)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: store.state.thread.count) {
                    withAnimation(.smooth) { proxy.scrollTo(store.state.thread.last?.id, anchor: .bottom) }
                }
            }
            .safeAreaInset(edge: .bottom) { inputBar }
            .safeAreaInset(edge: .top) {
                if let error = store.saveError {
                    InlineBanner(error) { store.retrySave() }.padding(.horizontal)
                }
            }
            .background(Theme.Colors.ground)
            .tint(Theme.Colors.accent)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    KoeHeader(status: status)
                }
                ToolbarItem(placement: .topBarLeading) {
                    // How far off autopilot you are; tap for Path.
                    if let drift = Drift.make(store.state, today: store.today, calendar: store.calendar) {
                        Button(action: openPath) {
                            Text(drift.score > 0 ? "+\(drift.score)" : "\(drift.score)")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                        .accessibilityLabel("\(drift.score) points off autopilot")
                        .accessibilityHint("Opens Path")
                        .accessibilityIdentifier("coach.drift")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    // One menu for everything that isn't the conversation.
                    Menu {
                        Button("Koe", systemImage: "dot.radiowaves.left.and.right") { showingAgent = true }
                            .accessibilityIdentifier("coach.agent")
                        Button("Commitments", systemImage: "checklist") { showingCommitments = true }
                            .accessibilityIdentifier("coach.commitments")
                        Button("What your AI knows", systemImage: "person.text.rectangle") { store.isAboutYouOpen = true }
                            .accessibilityIdentifier("coach.aboutYou")
                        if !store.hasDoneDeepReset {
                            Button("The full reset", systemImage: "sun.horizon") { store.openDeepReset() }
                                .accessibilityIdentifier("coach.deeper")
                        }
                    } label: {
                        Label("More", systemImage: "ellipsis")
                    }
                    .accessibilityIdentifier("coach.more")
                }
            }
            .sheet(isPresented: $showingCommitments) {
                CommitmentsSheet(store: store)
            }
            .sheet(isPresented: $showingAgent) {
                KoeAgentSheet(store: store)
            }
            .fullScreenCover(isPresented: $showingBrainDump) {
                if let dictation {
                    BrainDumpView(store: store, dictation: dictation)
                }
            }
        }
    }

    private var inputBar: some View {
        VStack(spacing: Theme.Spacing.s) {
            if draftIsEmpty, !inputFocused, !store.isThinking, store.state.pendingReasonFor == nil {
                Button("What should I do now?") { store.askWhatNow() }
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Theme.Colors.card, in: .capsule)
                    .overlay(Capsule().strokeBorder(Theme.Colors.accent, lineWidth: 1.5))
                    .buttonStyle(.plain)
                    .padding(.horizontal, Theme.Spacing.m)
                    .accessibilityIdentifier("coach.whatNow")
            }
            composer
        }
    }

    private var composer: some View {
        GlassEffectContainer {
            HStack(alignment: .bottom, spacing: Theme.Spacing.s) {
                TextField(placeholder, text: $draft, axis: .vertical)
                    .lineLimit(1 ... 5)
                    .focused($inputFocused)
                    .padding(.horizontal, Theme.Spacing.l)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .rect(cornerRadius: 22))
                    .submitLabel(.send)
                    .onSubmit(send)
                    .accessibilityIdentifier("coach.input")
                if draftIsEmpty, dictation != nil {
                    // Voice is the default way in: an empty field shows the mic, not a dead send button.
                    Button("Brain dump", systemImage: "mic.fill") { showingBrainDump = true }
                        .labelStyle(.iconOnly)
                        .inkButton()
                        .buttonBorderShape(.circle)
                        .controlSize(.large)
                        .disabled(store.isThinking)
                        .accessibilityIdentifier("coach.braindump")
                } else {
                    Button("Send", systemImage: "arrow.up", action: send)
                        .labelStyle(.iconOnly)
                        .inkButton()
                        .buttonBorderShape(.circle)
                        .controlSize(.large)
                        .disabled(draftIsEmpty || store.isThinking)
                        .accessibilityIdentifier("coach.send")
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.m)
        .padding(.vertical, Theme.Spacing.s)
    }

    /// "Go deeper" sits under the first day's messages (and while a reset is under way); after that
    /// the toolbar's sun keeps it one tap away until the full reset is done.
    private var showsDeeperCard: Bool {
        !store.hasDoneDeepReset && (store.deepResetInProgress || store.state.thread.count < 8)
    }

    /// The latest messages, with their positions in the whole thread.
    private var visibleThread: [(offset: Int, element: ThreadMessage)] {
        Array(store.state.thread.enumerated().suffix(shownCount))
    }

    private var hiddenCount: Int {
        max(0, store.state.thread.count - shownCount)
    }

    private var draftIsEmpty: Bool {
        draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var placeholder: String {
        store.state.pendingReasonFor == nil
            ? (dictation == nil ? String(localized: "Tell Koe what you'll do…") : String(localized: "Type, or tap the mic and talk…"))
            : String(localized: "What got in the way?")
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        Task { await store.say(text) }
    }

    /// "Thinking", "Back at 6:00 PM", or "Watching" under Koe's name.
    private var status: String {
        if store.isThinking {
            return String(localized: "Thinking")
        }
        if let next = nextCheckIn {
            return String(localized: "Back at \(next.formatted(date: .omitted, time: .shortened))")
        }
        return String(localized: "Watching")
    }

    /// When Koe will next speak up today, if anything is still waiting for its check-in time.
    private var nextCheckIn: Date? {
        let day = store.today
        return Agenda.open(for: day, in: store.state, calendar: store.calendar)
            .map { $0.commitment.checkInTime.on(day, calendar: store.calendar) }
            .filter { $0 > store.now }
            .min()
    }

    /// A timestamp when more than an hour passed since the previous message.
    private func showsTimestamp(at index: Int) -> Bool {
        let thread = store.state.thread
        guard index > 0 else { return true }
        return thread[index].at.timeIntervalSince(thread[index - 1].at) > 3600
    }
}

/// Koe's face in the navigation bar: a small orb, the name, and what it's doing.
struct KoeHeader: View {
    let status: String

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Circle()
                .fill(RadialGradient(
                    colors: [Theme.Colors.card, Theme.Colors.someday, Theme.Colors.accent],
                    center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 18
                ))
                .frame(width: 26, height: 26)
                .overlay(Circle().strokeBorder(Theme.Colors.accent.opacity(0.6), lineWidth: 1))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text("Koe").font(.headline)
                Text(status).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("coach.header")
    }
}

/// "Today 18:00": centered, with the time in mono.
struct Timestamp: View {
    let date: Date

    private var day: String {
        Calendar.current.isDateInToday(date)
            ? String(localized: "Today")
            : date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    var body: some View {
        // One text, so it wraps at large sizes instead of truncating the day.
        Text(verbatim: "\(day) \(date.formatted(date: .omitted, time: .shortened))")
            .multilineTextAlignment(.center)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.top, Theme.Spacing.m)
    }
}

struct EmptyThread: View {
    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            StatusTile(.listening, size: 64)
            Text("Brain dump to Koe.").font(.question)
            Text("\"Apply to Stripe by Friday, write every morning at 9.\" Koe will ask you about it at the right time.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(Theme.Spacing.xxl)
        .frame(maxWidth: .infinity)
    }
}

/// After the 60-second jump: the full 1-day reset, offered as an invitation, never a gate.
struct DeeperCard: View {
    let inProgress: Bool
    let open: () -> Void

    private var title: LocalizedStringKey {
        inProgress ? "Continue the full 1-day reset" : "Go deeper: the full 1-day reset"
    }

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Label(title, systemImage: "sun.horizon.fill")
                    .font(.subheadline.weight(.semibold))
                Text("A morning of hard questions, a few autopilot checks, an evening plan. About 45 minutes, whenever you're ready.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.l)
            .background(Theme.Colors.well, in: .rect(cornerRadius: Theme.Radius.card))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("coach.deeper.card")
    }
}

#Preview("Active coach") {
    CoachView(store: .preview())
}

#Preview("Empty, large text") {
    CoachView(store: .seeded({ var state = LifeState(); state.settings.onboardingDone = true; return state }()))
        .dynamicTypeSize(.accessibility2)
}
