import Core
import DesignSystem
import LifeKit
import SwiftUI

/// One entry in the coach thread.
struct MessageView: View {
    let message: ThreadMessage
    let store: LifeStore
    /// The latest open check-in: the only one with chips.
    var isCurrentAsk = true
    let openPath: () -> Void

    /// A card left open on a finished or withdrawn commitment shows how it ended, not buttons.
    private static func closed(_ commitment: Commitment) -> Outcome? {
        switch commitment.status {
        case .active: nil
        case .done: .done
        case .dropped: .dropped
        }
    }

    var body: some View {
        switch message.kind {
        case .text:
            Bubble(text: message.text, author: message.author)
        case let .checkIn(commitmentID, day, answer):
            if let commitment = store.state.commitment(commitmentID) {
                let outcome = answer ?? Self.closed(commitment)
                if outcome == nil, !isCurrentAsk {
                    // An older ask still open: a plain message; answer it on Path.
                    Bubble(text: message.text, author: .coach)
                } else {
                    CheckInCard(
                        commitment: commitment, question: message.text, answer: outcome,
                        streak: Agenda.streak(commitment, today: day, calendar: store.calendar)
                    ) { outcome in
                        store.answer(outcome, commitmentID: commitmentID, day: day)
                    }
                }
            } else {
                Bubble(text: message.text, author: .coach)
            }
        case let .added(ids, undone):
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                if !message.text.isEmpty {
                    Bubble(text: message.text, author: .coach)
                }
                if !undone {
                    TrackingCard(commitments: ids.compactMap(store.state.commitment)) {
                        store.undo(messageID: message.id)
                    }
                }
            }
        case let .nudge(commitmentID):
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Bubble(text: message.text, author: .coach)
                if store.state.commitment(commitmentID)?.status == .active {
                    Button("Drop it", systemImage: "xmark.square") { store.drop(commitmentID) }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                        .padding(.leading, Theme.Spacing.s)
                }
            }
        case let .futures(day):
            FuturesBubble(futures: TwoFutures.on(day, in: store.state, calendar: store.calendar), open: openPath)
        case let .voiceNote(seconds):
            VoiceNoteBubble(text: message.text, seconds: seconds)
        case .interrupt:
            InterruptBubble(text: message.text)
        case let .proposal(approvalID):
            ProposalCard(text: message.text, approval: store.state.koe.approvals.first { $0.id == approvalID }) { option in
                store.decide(approvalID, option: option)
            }
        }
    }
}

struct Bubble: View {
    let text: String
    let author: ThreadMessage.Author

    private var isUser: Bool {
        author == .user
    }

    var body: some View {
        Text(text)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(isUser ? Theme.Colors.onUserBubble : Color.primary)
            .background(
                isUser ? Theme.Colors.userBubble : Theme.Colors.coachBubble,
                in: .rect(cornerRadius: Theme.Radius.bubble, style: .continuous)
            )
            .containerRelativeFrame(.horizontal, alignment: isUser ? .trailing : .leading) { width, _ in width * 0.8 }
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
            .textSelection(.enabled)
            .accessibilityLabel(Text(isUser ? "You: \(text)" : "Koe: \(text)"))
    }
}

/// A check-in as Koe asks it: the question in a bubble, with chips to answer:
/// and When-style buttons: Done, Tomorrow, Drop.
///
/// The signature gesture: swipe right to check it off, swipe left and the card moves itself
/// to tomorrow, landing as a row that shows the new time. The buttons do the same for VoiceOver.
struct CheckInCard: View {
    let commitment: Commitment
    let question: String
    let answer: Outcome?
    let streak: Int
    let respond: (Outcome) -> Void

    @State private var drag: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    private let threshold: CGFloat = 96

    private var tomorrowLabel: String {
        String(localized: "Tomorrow, \(commitment.checkInTime.description)")
    }

    private var state: CheckState {
        switch answer {
        case .done?: .done
        case .dropped?: .cancelled
        default: .open
        }
    }

    var body: some View {
        Group {
            if let answer {
                TodoRow(commitment.title, state: state) {
                    HStack(spacing: Theme.Spacing.xs) {
                        switch answer {
                        case .done:
                            Tag(
                                streak > 1 ? String(localized: "\(streak) days in a row") : String(localized: "Done"),
                                symbol: "checkmark", color: Theme.Colors.accent
                            )
                        case .notToday:
                            Tag(tomorrowLabel, symbol: "arrow.turn.down.right", color: Theme.Colors.someday)
                                .transition(.push(from: .trailing))
                        case .dropped:
                            Tag(String(localized: "Dropped"))
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.s)
                .transition(.asymmetric(insertion: .push(from: .trailing), removal: .opacity))
            } else {
                card
                    .transition(.asymmetric(
                        insertion: .opacity,
                        removal: .move(edge: drag > 0 ? .trailing : .leading).combined(with: .opacity)
                    ))
            }
        }
        .animation(reduceMotion ? .default : .spring(duration: 0.45, bounce: 0.2), value: answer)
        .sensoryFeedback(trigger: answer) { _, new in
            switch new {
            case .done?: .success
            case .notToday?: .selection
            default: nil
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: abs(drag) > threshold)
    }

    /// The open card on top of what a swipe reveals.
    private var card: some View {
        ZStack {
            // Only in the view tree mid-swipe, so the hidden labels never reach accessibility audits.
            if drag != 0 {
                swipeReveal
            }
            // Koe's question in its own bubble, with the answers as chips under it, as in a text thread.
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(question)
                    .accessibilityLabel(Text("Koe: \(question)"))
                // A row at the default text size and smaller, a column above it, so no label is
                // clipped. AnyLayout keeps the buttons' identity when the size changes (ViewThatFits
                // would rebuild them, which the Dynamic Type audit reports as unsupported).
                let layout = typeSize > .large
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.s))
                    : AnyLayout(HStackLayout(spacing: Theme.Spacing.s))
                layout { buttons }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.Colors.coachBubble, in: .rect(cornerRadius: Theme.Radius.bubble, style: .continuous))
            .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in width * 0.85 }
            .frame(maxWidth: .infinity, alignment: .leading)
            .offset(x: drag)
            .rotationEffect(.degrees(reduceMotion ? 0 : Double(drag) / 60), anchor: .bottom)
            .gesture(swipe)
        }
    }

    /// Under the card: "Done" on the left, the new time on the right, ink once past the threshold.
    private var swipeReveal: some View {
        HStack {
            Label("Done", systemImage: "checkmark.square.fill")
                .opacity(drag > 0 ? 1 : 0)
                .foregroundStyle(drag > threshold ? Theme.Colors.accent : .secondary)
            Spacer()
            Label(tomorrowLabel, systemImage: "arrow.turn.down.right")
                .labelStyle(.titleAndIcon)
                .opacity(drag < 0 ? 1 : 0)
                .foregroundStyle(-drag > threshold ? Theme.Colors.accent : .secondary)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, Theme.Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.well, in: .rect(cornerRadius: Theme.Radius.card, style: .continuous))
        .accessibilityHidden(true)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                drag = value.translation.width
            }
            .onEnded { _ in
                if drag > threshold {
                    respond(.done)
                } else if drag < -threshold {
                    respond(.notToday)
                } else {
                    withAnimation(.spring(duration: 0.35, bounce: 0.3)) { drag = 0 }
                }
            }
    }

    @ViewBuilder private var buttons: some View {
        chip("Done", filled: true) { respond(.done) }
            .accessibilityIdentifier("checkin.done")
        chip("Tomorrow") { respond(.notToday) }
            .accessibilityIdentifier("checkin.tomorrow")
        chip("Drop") { respond(.dropped) }
            .accessibilityIdentifier("checkin.drop")
    }

    private func chip(_ title: LocalizedStringKey, filled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .fixedSize()
                .padding(.horizontal, 14)
                .frame(minHeight: 30)
                .foregroundStyle(filled ? Theme.Colors.onAccent : Color.primary)
                .background(filled ? Theme.Colors.accent : Theme.Colors.well, in: .capsule)
                .padding(.vertical, 7) // 44pt hit area
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Koe added commitments from what you said: shown as fresh to-dos, with Undo.
struct TrackingCard: View {
    let commitments: [Commitment]
    let undo: () -> Void

    var body: some View {
        OpenCard {
            HStack {
                Text("Added").font(.heading).foregroundStyle(Theme.Colors.accent)
                Spacer()
                Button("Undo", action: undo).font(.subheadline)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
                    .accessibilityIdentifier("tracking.undo")
            }
            ForEach(commitments) { commitment in
                TodoRow(commitment.title, state: .open) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Tag(commitment.schedule.label)
                        Tag(commitment.checkInTime.description, symbol: "bell")
                    }
                }
            }
        }
    }
}

struct FuturesBubble: View {
    let futures: TwoFutures
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            OpenCard {
                HStack(spacing: Theme.Spacing.m) {
                    ProgressPie(futures.kept ?? 0, color: Theme.Colors.star, size: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(futures.headline).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                        Text("Open Path").font(.meta).foregroundStyle(Theme.Colors.accent)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("coach.futures")
    }
}

/// Your brain dump in the thread: an ink block with its length, the transcript folded to four lines.
struct VoiceNoteBubble: View {
    let text: String
    let seconds: Int
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                Text("Brain dump")
                if seconds > 0 {
                    Text("· \(seconds / 60):\(String(format: "%02d", seconds % 60))").monospacedDigit()
                }
            }
            .font(.caption.weight(.semibold))
            .opacity(0.7)
            Text(text)
                .lineLimit(expanded ? nil : 4)
            if !expanded, text.count > 160 {
                Button("Show all") { withAnimation(.snappy) { expanded = true } }
                    .font(.caption.weight(.semibold))
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                    .opacity(0.7)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .foregroundStyle(Theme.Colors.onUserBubble)
        .background(Theme.Colors.userBubble, in: .rect(cornerRadius: Theme.Radius.bubble, style: .continuous))
        .containerRelativeFrame(.horizontal, alignment: .trailing) { width, _ in width * 0.85 }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Your brain dump: \(text)"))
    }
}
