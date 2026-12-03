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
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Bubble(text: message.text, author: .coach)
                if answer == nil, store.state.commitment(commitmentID)?.status == .active {
                    CheckInChips { outcome in store.answer(outcome, commitmentID: commitmentID, day: day) }
                }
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
                    Button("Drop it") { store.drop(commitmentID) }
                        .buttonStyle(.bordered)
                        .tint(Theme.Colors.textOnInk)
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

    var body: some View {
        Text(text)
            .font(.body)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(author == .user ? .white : Theme.Colors.textOnInk)
            .background(author == .user ? Theme.Colors.userBubble : Theme.Colors.coachBubble, in: .rect(cornerRadius: Theme.Radius.bubble))
            .frame(maxWidth: 320, alignment: author == .user ? .trailing : .leading)
            .frame(maxWidth: .infinity, alignment: author == .user ? .trailing : .leading)
            .textSelection(.enabled)
            .accessibilityLabel(Text(author == .user ? "You: \(text)" : "Koe: \(text)"))
    }
}

/// Done / Tomorrow / Drop, answered in one tap.
struct CheckInChips: View {
    let answer: (Outcome) -> Void

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Button("Done") { answer(.done) }
                .buttonStyle(.borderedProminent)
                .tint(Theme.Colors.done)
                .foregroundStyle(Color(red: 0, green: 0.13, blue: 0.05))
                .accessibilityIdentifier("checkin.done")
            Button("Tomorrow") { answer(.notToday) }
                .buttonStyle(.bordered)
                .tint(Theme.Colors.textOnInk)
                .accessibilityIdentifier("checkin.tomorrow")
            Button("Drop") { answer(.dropped) }
                .buttonStyle(.bordered)
                .tint(Theme.Colors.textOnInk)
                .accessibilityIdentifier("checkin.drop")
        }
        .buttonBorderShape(.capsule)
    }
}

/// "Tracking" card shown when Koe adds commitments from what you said, with Undo.
struct TrackingCard: View {
    let commitments: [Commitment]
    let undo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack {
                Text("Tracking").font(.footnote).foregroundStyle(Theme.Colors.mutedOnInk)
                Spacer()
                Button("Undo", action: undo).font(.footnote.weight(.semibold))
                    .accessibilityIdentifier("tracking.undo")
            }
            ForEach(commitments) { commitment in
                HStack {
                    Text(commitment.title).font(.subheadline)
                    Spacer()
                    Text("\(commitment.schedule.label) · \(commitment.checkInTime.description)")
                        .font(.caption)
                        .foregroundStyle(Theme.Colors.mutedOnInk)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: 320, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.Colors.inkRaised))
    }
}

struct FuturesBubble: View {
    let futures: TwoFutures
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                Eyebrow("Two Futures · today")
                Text(futures.headline).font(.display(.title3)).multilineTextAlignment(.leading)
                FuturesBar(forVision: futures.forVision, forAntiVision: futures.forAntiVision, height: 28)
                Text("See it and share").font(.footnote.weight(.semibold)).foregroundStyle(Theme.Colors.gold)
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: 320, alignment: .leading)
            .background(Color(red: 0.08, green: 0.08, blue: 0.086), in: .rect(cornerRadius: Theme.Radius.card))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("coach.futures")
    }
}
