import Core
import DesignSystem
import LifeKit
import SwiftUI

/// One entry in the coach thread.
struct MessageView: View {
    let message: ThreadMessage
    let store: LifeStore
    let openFutures: () -> Void

    var body: some View {
        switch message.kind {
        case .text:
            Bubble(text: message.text, author: message.author)
        case let .checkIn(commitmentID, day, answer):
            if let commitment = store.state.commitment(commitmentID) {
                CheckInCard(
                    commitment: commitment, question: message.text, answer: answer,
                    streak: Agenda.streak(commitment, today: day, calendar: store.calendar)
                ) { outcome in
                    store.answer(outcome, commitmentID: commitmentID, day: day)
                }
            } else {
                Bubble(text: message.text, author: .coach)
            }
        case let .added(ids, undone):
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                if !message.text.isEmpty { Bubble(text: message.text, author: .coach) }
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
                        .padding(.leading, Theme.Spacing.s)
                }
            }
        case let .futures(day):
            FuturesBubble(futures: TwoFutures.on(day, in: store.state, calendar: store.calendar), open: openFutures)
        }
    }
}

struct Bubble: View {
    let text: String
    let author: ThreadMessage.Author

    private var isUser: Bool { author == .user }

    var body: some View {
        Text(text)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(isUser ? Color.white : Color.primary)
            .background(isUser ? Theme.Colors.userBubble : Theme.Colors.coachBubble, in: .rect(cornerRadius: Theme.Radius.bubble, style: .continuous))
            .containerRelativeFrame(.horizontal, alignment: isUser ? .trailing : .leading) { width, _ in width * 0.8 }
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
            .textSelection(.enabled)
            .accessibilityLabel(Text(isUser ? "You: \(text)" : "Koe: \(text)"))
    }
}

/// A check-in as an open to-do: the checkbox and title, Koe's question as the note,
/// and When-style buttons: Done, Tomorrow, Drop.
struct CheckInCard: View {
    let commitment: Commitment
    let question: String
    let answer: Outcome?
    let streak: Int
    let respond: (Outcome) -> Void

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
                            Tag(streak > 1 ? String(localized: "\(streak) days in a row") : String(localized: "Done"), symbol: "checkmark", color: Theme.Colors.accent)
                        case .notToday:
                            Tag(String(localized: "Tomorrow"), symbol: "calendar", color: Theme.Colors.someday)
                        case .dropped:
                            Tag(String(localized: "Dropped"))
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.s)
            } else {
                OpenCard {
                    TodoRow(commitment.title, state: .open, toggle: { respond(.done) }) {
                        Text(question).font(.notes).foregroundStyle(.secondary)
                    }
                    HStack(spacing: Theme.Spacing.s) {
                        Tag(commitment.schedule.label, symbol: commitment.schedule.isRecurring ? "repeat" : "flag", color: commitment.schedule.isRecurring ? .secondary : Theme.Colors.deadline)
                        Tag(commitment.checkInTime.description, symbol: "bell")
                    }
                    Divider()
                    ViewThatFits {
                        HStack(spacing: Theme.Spacing.xl) { buttons }
                        VStack(alignment: .leading, spacing: Theme.Spacing.m) { buttons }
                    }
                }
            }
        }
        .animation(.snappy, value: answer)
        .sensoryFeedback(trigger: answer) { _, new in
            switch new {
            case .done?: .success
            case .notToday?: .selection
            default: nil
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button("Done", systemImage: "checkmark.square.fill") { respond(.done) }
            .foregroundStyle(Theme.Colors.accent)
            .accessibilityIdentifier("checkin.done")
        Button("Tomorrow", systemImage: "calendar") { respond(.notToday) }
            .foregroundStyle(Theme.Colors.someday)
            .accessibilityIdentifier("checkin.tomorrow")
        Button("Drop", systemImage: "xmark.square") { respond(.dropped) }
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("checkin.drop")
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
                    ProgressPie(futures.needle, color: Theme.Colors.star, size: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(futures.headline).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                        Text("Open Two Futures").font(.meta).foregroundStyle(Theme.Colors.accent)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("coach.futures")
    }
}
