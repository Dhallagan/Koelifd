import Core
import DesignSystem
import LifeKit
import SwiftUI

/// The coach: one conversation that texts first, remembers what you said you'd do,
/// and asks "Did you…?" with Done / Tomorrow / Drop.
public struct CoachView: View {
    @Bindable private var store: LifeStore
    private let openFutures: () -> Void
    @State private var draft = ""
    @State private var showingCommitments = false
    @FocusState private var inputFocused: Bool

    public init(store: LifeStore, openFutures: @escaping () -> Void = {}) {
        self.store = store
        self.openFutures = openFutures
    }

    public var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        if store.state.thread.isEmpty {
                            EmptyThread()
                        }
                        ForEach(Array(store.state.thread.enumerated()), id: \.element.id) { index, message in
                            if showsTimestamp(at: index) {
                                Text(message.at.formatted(.relative(presentation: .named)) + " · " + message.at.formatted(date: .omitted, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(Theme.Colors.mutedOnInk)
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, Theme.Spacing.m)
                            }
                            MessageView(message: message, store: store, openFutures: openFutures)
                                .id(message.id)
                        }
                        if store.isThinking {
                            TypingIndicator().id("typing")
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.m)
                    .padding(.bottom, Theme.Spacing.m)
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
            .background(Theme.Colors.ink)
            .foregroundStyle(Theme.Colors.textOnInk)
            .navigationTitle("Koe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Commitments", systemImage: "checklist") { showingCommitments = true }
                        .accessibilityIdentifier("coach.commitments")
                }
            }
            .sheet(isPresented: $showingCommitments) {
                CommitmentsSheet(store: store)
            }
        }
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: Theme.Spacing.s) {
            TextField(placeholder, text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .focused($inputFocused)
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.vertical, 10)
                .glassEffect(.regular, in: .rect(cornerRadius: 22))
                .submitLabel(.send)
                .onSubmit(send)
                .accessibilityIdentifier("coach.input")
            Button("Send", systemImage: "arrow.up", action: send)
                .labelStyle(.iconOnly)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .tint(Theme.Colors.userBubble)
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isThinking)
                .accessibilityIdentifier("coach.send")
        }
        .padding(.horizontal, Theme.Spacing.m)
        .padding(.vertical, Theme.Spacing.s)
    }

    private var placeholder: String {
        store.state.coach.awaitingReasonFor == nil
            ? String(localized: "Tell Koe what you'll do…")
            : String(localized: "What got in the way?")
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        Task { await store.say(text) }
    }

    /// A timestamp when more than an hour passed since the previous message.
    private func showsTimestamp(at index: Int) -> Bool {
        let thread = store.state.thread
        guard index > 0 else { return true }
        return thread[index].at.timeIntervalSince(thread[index - 1].at) > 3_600
    }
}

struct EmptyThread: View {
    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            Text("Tell Koe what you're going to do.").font(.display(.title2))
            Text("\"Apply to Stripe by Friday, write every morning at 9.\" Koe will ask you about it at the right time.")
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.mutedOnInk)
        }
        .multilineTextAlignment(.center)
        .padding(Theme.Spacing.xxl)
        .frame(maxWidth: .infinity)
    }
}

struct TypingIndicator: View {
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { _ in Circle().frame(width: 7, height: 7) }
        }
        .foregroundStyle(Theme.Colors.mutedOnInk)
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(Theme.Colors.coachBubble, in: .rect(cornerRadius: Theme.Radius.bubble))
        .accessibilityLabel("Koe is thinking")
    }
}

#Preview("Active coach") {
    CoachView(store: .preview())
}

#Preview("Empty, large text") {
    CoachView(store: .seeded({ var state = LifeState(); state.settings.onboardingDone = true; return state }()))
        .dynamicTypeSize(.accessibility2)
}
