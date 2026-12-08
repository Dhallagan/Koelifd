import Core
import DesignSystem
import SwiftUI

/// A daily autopilot interrupt: Koe's question, marked so it reads as a pattern break.
struct InterruptBubble: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Label("Interrupt", systemImage: "bolt.horizontal")
                .font(.meta.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(text).font(.body.weight(.medium))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.Colors.coachBubble, in: .rect(cornerRadius: Theme.Radius.bubble, style: .continuous))
        .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in width * 0.8 }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Koe interrupt: \(text)"))
    }
}

/// A change Koe proposes and waits on. Once answered it shows the choice instead of buttons.
struct ProposalCard: View {
    let text: String
    let approval: Approval?
    let choose: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text(text)
            if let approval {
                if let answer = approval.answer, approval.options.indices.contains(answer) {
                    Label(approval.options[answer], systemImage: "checkmark")
                        .font(.meta)
                        .foregroundStyle(.secondary)
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Theme.Spacing.s) { buttons(approval) }
                        VStack(alignment: .leading, spacing: Theme.Spacing.s) { buttons(approval) }
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Theme.Colors.coachBubble, in: .rect(cornerRadius: Theme.Radius.bubble, style: .continuous))
        .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in width * 0.85 }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func buttons(_ approval: Approval) -> some View {
        ForEach(Array(approval.options.enumerated()), id: \.offset) { index, option in
            Button(option) { choose(index) }
                .buttonStyle(.bordered)
                .tint(index == 0 ? Theme.Colors.accent : .secondary)
                .frame(minHeight: 44)
                .accessibilityIdentifier("proposal.option.\(index)")
        }
    }
}

#Preview("Proposal") {
    ProposalCard(
        text: "\"Apply to Stripe\" has slipped 3 days running. Shrink it so you still get a vote, drop it, or keep it as it is?",
        approval: Approval(kind: .redoReset, createdAt: .now)
    ) { _ in }
        .padding()
}

#Preview("Interrupt") {
    InterruptBubble(text: "Am I moving toward \"a desk job I resent at 45\" or \"my own studio\"?").padding()
}
