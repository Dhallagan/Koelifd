import Core
import DesignSystem
import LifeKit
import SwiftUI
import VoiceInput

/// The 60-second jump (spec 0003): the front door. Tap what's true, see your two futures, pick a
/// first move, and Koe checks on it today. The full 1-day reset waits in the coach as "go deeper".
struct JumpView: View {
    let store: LifeStore

    enum Step: Int, CaseIterable {
        case welcome, autopilot, wants, move, futures, checkIns
    }

    init(store: LifeStore) {
        self.store = store
        // The welcome is for a first open. Someone who imported, set a reset aside, or was seeded
        // past it goes straight to the first question.
        let skipsWelcome = store.jumpSkipsWelcome || store.state.aboutYou != nil || store.state.reset != nil
        _step = State(initialValue: skipsWelcome ? .autopilot : .welcome)
    }

    @State private var step: Step
    @State private var autopilot: [String] = []
    @State private var wants: [String] = []
    @State private var ownAutopilot = ""
    @State private var ownWant = ""
    @State private var pickedMove: String?
    @State private var ownMove = ""
    @State private var showingOwnMove = false
    @State private var showingImport = false
    /// The import was opened from the welcome, so closing it moves on to the first question.
    @State private var importFromWelcome = false

    /// First-move suggestions: the import's moves first (spec 0004), then the picks'.
    private var suggestions: [String] {
        Jump.moves(for: wants, imported: store.state.aboutYou?.moves ?? [])
    }

    private var firstMove: String {
        let own = ownMove.trimmingCharacters(in: .whitespacesAndNewlines)
        return showingOwnMove && !own.isEmpty ? own : (pickedMove ?? "")
    }

    private var moveDraft: CommitmentParser.Draft? {
        guard !firstMove.isEmpty else { return nil }
        return AboutYouImport.timedMoveDraft(firstMove, at: store.now, calendar: store.calendar)
            ?? CommitmentParser(calendar: store.calendar).parse(firstMove, today: store.today).first
            ?? CommitmentParser.Draft(title: firstMove, schedule: .daily, checkInTime: .evening)
    }

    var body: some View {
        Group {
            switch step {
            case .welcome:
                WelcomeStep(
                    start: { go(.autopilot) },
                    importFromAI: {
                        importFromWelcome = true
                        showingImport = true
                    },
                    skip: { store.skipReset() }
                )
            case .autopilot:
                PickStep(
                    index: 0,
                    title: "Nothing changes for five years. Where are you?",
                    options: Jump.autopilot,
                    picks: $autopilot,
                    own: $ownAutopilot,
                    // The welcome carries the engraved hero, so the import row fits above the fold here.
                    showsHero: false,
                    next: { go(.wants) },
                    back: nil,
                    skip: { store.skipReset() },
                    importFromAI: { showingImport = true },
                    hasImported: store.state.aboutYou != nil
                )
            case .wants:
                PickStep(
                    index: 1,
                    title: "Now the other one. What do you want instead?",
                    options: Jump.wants,
                    picks: $wants,
                    own: $ownWant,
                    showsHero: false,
                    next: {
                        if pickedMove == nil || !suggestions.contains(pickedMove ?? "") {
                            pickedMove = suggestions.first
                        }
                        go(.move)
                    },
                    back: { go(.autopilot) },
                    skip: nil
                )
            case .move:
                moveStep
            case .futures:
                futuresStep
            case .checkIns:
                checkInsStep
            }
        }
        .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)).combined(with: .opacity))
        .background(Theme.Colors.ground)
        .tint(Theme.Colors.accent)
        .sensoryFeedback(.selection, trigger: step)
        .sheet(isPresented: $showingImport, onDismiss: afterImport) {
            AboutYouSheet(store: store)
        }
    }

    /// Closing the import opened from the welcome moves on to the first question.
    private func afterImport() {
        guard importFromWelcome else { return }
        importFromWelcome = false
        go(.autopilot)
    }

    private func go(_ next: Step) {
        withAnimation(.snappy) { step = next }
    }

    // MARK: First move

    private var moveStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                StepHeader(index: 2)
                Text("Your first move. Koe checks on it today.")
                    .font(.question)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Theme.Spacing.l)
                    .accessibilityAddTraits(.isHeader)
                Text("Small enough to do today.")
                    .font(.notes)
                    .foregroundStyle(.secondary)
                    .padding(.top, Theme.Spacing.s)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(suggestions, id: \.self) { move in
                        let isOn = !showingOwnMove && pickedMove == move
                        Button {
                            showingOwnMove = false
                            pickedMove = move
                        } label: {
                            TodoRow(move, state: isOn ? .done : .open) {
                                if let draft = AboutYouImport.timedMoveDraft(move, at: store.now, calendar: store.calendar)
                                    ?? CommitmentParser(calendar: store.calendar).parse(move, today: store.today).first
                                {
                                    Tag(draft.schedule.label, symbol: "repeat")
                                    Tag("\(draft.checkInTime)", symbol: "bell")
                                }
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                        .accessibilityIdentifier("jump.move")
                        Divider()
                    }
                    Button {
                        showingOwnMove = true
                    } label: {
                        TodoRow(String(localized: "Something else…"), state: showingOwnMove ? .done : .open) { EmptyView() }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("jump.move.own")
                    if showingOwnMove {
                        OwnWords(text: $ownMove, placeholder: "Write 500 words every morning", id: "jump.move.text")
                            .padding(.top, Theme.Spacing.s)
                    }
                }
                .padding(.top, Theme.Spacing.l)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            BottomBar {
                Button { go(.futures) } label: {
                    Text("Show me my two futures").frame(maxWidth: .infinity)
                }
                .inkButton()
                .controlSize(.large)
                .disabled(firstMove.isEmpty)
                .accessibilityIdentifier("jump.next")
                Button("Back") { go(.wants) }.font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Two futures (the aha)

    private var card: JumpCard {
        JumpCard(
            identity: Jump.identity(wants, own: ownWant),
            newYou: Jump.newYou(wants, own: ownWant),
            oldYou: Jump.oldYou(autopilot, own: ownAutopilot),
            firstMove: moveDraft?.title ?? firstMove
        )
    }

    /// The shared image carries only the app's own words (the picks and a suggested move), never
    /// anything typed, spoken or imported (state map: no user-written text on the share card).
    private var shareCard: JumpCard {
        JumpCard(
            identity: Jump.identity(wants),
            newYou: Jump.newYou(wants),
            oldYou: Jump.oldYou(autopilot),
            // A move from the ChatGPT/Claude import is the person's own material too, so it stays off.
            firstMove: showingOwnMove || !Jump.suggestedMoves(for: wants).contains(firstMove) ? "" : (moveDraft?.title ?? "")
        )
    }

    private var futuresStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                ListTitle("Two futures", symbol: "star.fill", color: Theme.Colors.star)
                card
                    .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("jump.card")
                Text("Every kept commitment bends the line up. Every skipped one leaves you where autopilot was taking you.")
                    .font(.notes)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.l)
        }
        .safeAreaInset(edge: .bottom) {
            BottomBar {
                Button { go(.checkIns) } label: {
                    Text("Hold me to it").frame(maxWidth: .infinity)
                }
                .inkButton()
                .controlSize(.large)
                .accessibilityIdentifier("jump.hold")
                if !wants.isEmpty, let image = shareCard.rendered() {
                    ShareLink(item: image, preview: SharePreview(String(localized: "My two futures"), image: image)) {
                        Label("Share my two futures", systemImage: "square.and.arrow.up")
                    }
                    .font(.subheadline)
                    .accessibilityIdentifier("jump.share")
                }
            }
        }
    }

    // MARK: Soft ask

    private var checkInsStep: some View {
        VStack(spacing: 0) {
            NotificationPreview(
                question: moveDraft.map(Jump.checkInPreview(for:)) ?? "",
                time: moveDraft.map { "\($0.checkInTime)" } ?? ""
            )
            .frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text("This is the only kind of text Koe sends.")
                    .font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("One check-in per commitment, at the time you set. Answer Done, Tomorrow or Drop right from the lock screen.")
                    .font(.notes)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: Theme.Spacing.m) {
                    Button { finish(askNotifications: true) } label: {
                        Text("Turn on check-ins").frame(maxWidth: .infinity)
                    }
                    .inkButton()
                    .controlSize(.large)
                    .accessibilityIdentifier("jump.notifications.on")
                    Button("Not now") { finish(askNotifications: false) }
                        .font(.subheadline)
                        .accessibilityIdentifier("jump.notifications.later")
                }
                .padding(.top, Theme.Spacing.l)
            }
            .padding(Theme.Spacing.xl)
            .background(Theme.Colors.ground, in: .rect(topLeadingRadius: 28, topTrailingRadius: 28))
        }
        .background(Theme.Colors.tile.ignoresSafeArea())
    }

    private func finish(askNotifications: Bool) {
        store.finishJump(
            autopilot: autopilot, wants: wants, ownAutopilot: ownAutopilot, ownWant: ownWant,
            firstMove: firstMove, askNotifications: askNotifications
        )
    }
}

#Preview("Jump") {
    JumpView(store: .seeded(LifeState()))
}

#Preview("Jump, dark, large text") {
    JumpView(store: .seeded(LifeState()))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}

#Preview("Card") {
    JumpCard(
        identity: Jump.identity(["w.own", "w.make"]),
        newYou: Jump.newYou(["w.own", "w.make"]),
        oldYou: Jump.oldYou(["ap.desk", "ap.scroll"]),
        firstMove: "Make something for 30 minutes"
    )
    .padding()
    .background(Theme.Colors.well)
}
