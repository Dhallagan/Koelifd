import Core
import DesignSystem
import SwiftUI

/// The evening card worth posting: a green "day pass".
struct ShareCard: View {
    let futures: TwoFutures
    let identity: String
    let dayNumber: Int
    let date: Date
    let week: [(label: String, vote: DayVote)]

    /// "I am a writer who ships" / "a writer who ships" → "the writer". Falls back to "the life I want".
    var who: String {
        var rest = identity.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["i am ", "i'm "] where rest.lowercased().hasPrefix(prefix) {
            rest = String(rest.dropFirst(prefix.count))
        }
        for article in ["a ", "an "] where rest.lowercased().hasPrefix(article) {
            let noun = rest.dropFirst(article.count).split(whereSeparator: { $0 == " " || $0 == "," }).first.map(String.init) ?? ""
            if !noun.isEmpty { return "the " + noun.trimmingCharacters(in: .punctuationCharacters) }
        }
        return String(localized: "the life I want")
    }

    var title: String {
        if futures.forVision == 0 && futures.forAntiVision == 0 { return String(localized: "Day \(dayNumber). Still deciding.") }
        return futures.forVision >= futures.forAntiVision
            ? String(localized: "Today I voted for \(who).")
            : String(localized: "Today the old me won. Tomorrow's a new vote.")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)).uppercased())
                Spacer()
                Text("DAY \(dayNumber)")
            }
            .font(.system(.footnote, design: .monospaced).weight(.semibold))
            Text(title)
                .font(.system(size: 34, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Spacing.xl)
            WeekStrip(days: week, ink: Theme.Colors.shareInk)
                .padding(.top, Theme.Spacing.xl)
            Text("\(futures.forVision) of \(futures.forVision + futures.forAntiVision + futures.open) kept")
                .font(.system(.title2, design: .monospaced).bold())
                .padding(.top, Theme.Spacing.m)
            Spacer(minLength: Theme.Spacing.l)
            TicketDivider()
            Text("made with Koelife").font(.footnote).padding(.top, Theme.Spacing.m)
        }
        .foregroundStyle(Theme.Colors.shareInk)
        .padding(Theme.Spacing.xl)
        .frame(width: 360, height: 450, alignment: .topLeading)
        .background(Theme.Colors.shareGround, in: .rect(cornerRadius: Theme.Radius.shareCard, style: .continuous))
        .environment(\.dynamicTypeSize, .large)
    }
}

/// Dashed line with two notches: the ticket cue.
struct TicketDivider: View {
    var body: some View {
        ZStack {
            Line().stroke(Theme.Colors.shareInk.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                .frame(height: 2)
            HStack {
                Circle().fill(Color(uiColor: .systemGroupedBackground)).frame(width: 24, height: 24).offset(x: -36)
                Spacer()
                Circle().fill(Color(uiColor: .systemGroupedBackground)).frame(width: 24, height: 24).offset(x: 36)
            }
        }
        .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
        }
    }
}

/// Preview of the card with a ShareLink for the rendered image.
struct ShareSheet: View {
    let card: ShareCard
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.Spacing.xl) {
                card.accessibilityElement(children: .combine)
                if let image = rendered() {
                    ShareLink(item: image, preview: SharePreview(card.title, image: image)) {
                        Label("Share today", systemImage: "square.and.arrow.up").frame(maxWidth: 280)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("share.link")
                }
                Text("Only the card is shared.").font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemGroupedBackground))
            .tint(Theme.Colors.signal)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
    }

    @MainActor
    private func rendered() -> Image? {
        let renderer = ImageRenderer(content: card)
        renderer.scale = max(displayScale, 3)
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}

#Preview("Share card") {
    ShareCard(
        futures: TwoFutures(day: DayKey(.now), forVision: 3, forAntiVision: 1, open: 0),
        identity: "I am a writer who ships", dayNumber: 12, date: .now,
        week: [("M", .toward), ("T", .toward), ("W", .mixed), ("T", .toward), ("F", .empty), ("S", .empty), ("S", .empty)]
    )
}
