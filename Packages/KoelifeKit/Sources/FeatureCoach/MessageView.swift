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
                    Button("Drop it", systemImage: StatusKind.dropped.symbol) { store.drop(commitmentID) }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .tint(.secondary)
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
            .foregroundStyle(isUser ? Theme.Colors.onUserBubble : Theme.Colors.onCoachBubble)
            .background(isUser ? Theme.Colors.userBubble : Theme.Colors.coachBubble, in: shape)
            .containerRelativeFrame(.horizontal, alignment: isUser ? .trailing : .leading) { width, _ in width * 0.78 }
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
            .textSelection(.enabled)
            .accessibilityLabel(Text(isUser ? "You: \(text)" : "Koe: \(text)"))
    }

    /// 20-pt corners with a smaller 6-pt corner on the tail side.
    private var shape: UnevenRoundedRectangle {
        let big = Theme.Radius.bubble
        let tail = Theme.Radius.bubbleTail
        return UnevenRoundedRectangle(
            topLeadingRadius: big, bottomLeadingRadius: isUser ? big : tail,
            bottomTrailingRadius: isUser ? tail : big, topTrailingRadius: big, style: .continuous
        )
    }
}

/// A check-in as a card: the commitment, Koe's question, and Done / Tomorrow / Drop.
/// After an answer the chips collapse into a status pill.
struct CheckInCard: View {
    let commitment: Commitment
    let question: String
    let answer: Outcome?
    let streak: Int
    let respond: (Outcome) -> Void
    @Namespace private var namespace
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(commitment.title).font(.headline)
                    Text("\(commitment.schedule.label) · \(commitment.checkInTime.description)")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: Theme.Spacing.s)
                if let answer, !typeSize.isAccessibilitySize {
                    pill(for: answer).matchedGeometryEffect(id: "status", in: namespace)
                }
            }
            if let answer {
                if typeSize.isAccessibilitySize { pill(for: answer) }
            } else {
                Text(question)
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Theme.Spacing.s)) : AnyLayout(HStackLayout(spacing: Theme.Spacing.s))
                layout {
                    chip("Done", kind: .kept, outcome: .done, id: "checkin.done")
                    chip("Tomorrow", kind: .moved, outcome: .notToday, id: "checkin.tomorrow")
                    chip("Drop", kind: .dropped, outcome: .dropped, id: "checkin.drop")
                }
                .matchedGeometryEffect(id: "status", in: namespace)
            }
        }
        .padding(Theme.Spacing.l)
        .background(Theme.Colors.surface, in: .rect(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).strokeBorder(Color(uiColor: .separator), lineWidth: 0.5)
        }
        .animation(.snappy, value: answer)
        .sensoryFeedback(trigger: answer) { _, new in
            switch new {
            case .done?: .success
            case .notToday?: .selection
            default: nil
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func chip(_ title: LocalizedStringKey, kind: StatusKind, outcome: Outcome, id: String) -> some View {
        Button { respond(outcome) } label: {
            Label(title, systemImage: kind == .dropped ? "xmark" : kind.symbol)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.plain)
        .foregroundStyle(kind == .dropped ? Color.secondary : kind.color)
        .background(kind.tint, in: .capsule)
        .accessibilityIdentifier(id)
    }

    private func pill(for answer: Outcome) -> StatusPill {
        switch answer {
        case .done: StatusPill(.kept, streak > 1 ? String(localized: "Kept · \(streak) days") : String(localized: "Kept"))
        case .notToday: StatusPill(.moved, String(localized: "Moved to tomorrow"))
        case .dropped: StatusPill(.dropped, String(localized: "Dropped"))
        }
    }
}

/// "Tracking" card shown when Koe adds commitments from what you said, with Undo.
struct TrackingCard: View {
    let commitments: [Commitment]
    let undo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                SectionLabel("Tracking")
                Spacer()
                Button("Undo", action: undo).font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("tracking.undo")
            }
            .padding(.bottom, Theme.Spacing.s)
            ForEach(commitments) { commitment in
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: StatusKind.open.symbol).foregroundStyle(StatusKind.open.color).accessibilityHidden(true)
                    Text(commitment.title).font(.headline)
                    Spacer()
                    Text(commitment.checkInTime.description).font(.index).foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(Theme.Spacing.l)
        .background(Theme.Colors.surface, in: .rect(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).strokeBorder(Color(uiColor: .separator), lineWidth: 0.5)
        }
    }
}

struct FuturesBubble: View {
    let futures: TwoFutures
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: Theme.Spacing.l) {
                Text("\(futures.forVision)").font(.system(size: 40, weight: .bold).monospacedDigit())
                    .foregroundStyle(Theme.Colors.signal)
                VStack(alignment: .leading, spacing: 2) {
                    Text(futures.headline).font(.headline).multilineTextAlignment(.leading)
                    Text("See Two Futures").font(.footnote.weight(.semibold)).foregroundStyle(Theme.Colors.signal)
                }
                Spacer(minLength: 0)
            }
            .padding(Theme.Spacing.l)
            .background(Theme.Colors.surface, in: .rect(cornerRadius: Theme.Radius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).strokeBorder(Color(uiColor: .separator), lineWidth: 0.5)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("coach.futures")
    }
}
