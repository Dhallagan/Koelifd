import Core
import DesignSystem
import SwiftUI

/// The evening card worth posting: today as a checked-off list.
struct ShareCard: View {
    let futures: TwoFutures
    let identity: String
    let dayNumber: Int
    let date: Date

    /// "I am a writer who ships" / "a writer who ships" → "the writer". Falls back to "the life I want".
    var who: String {
        var rest = identity.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["i am ", "i'm "] where rest.lowercased().hasPrefix(prefix) {
            rest = String(rest.dropFirst(prefix.count))
        }
        for article in ["a ", "an "] where rest.lowercased().hasPrefix(article) {
            let noun = rest.dropFirst(article.count).split(whereSeparator: { $0 == " " || $0 == "," }).first.map(String.init) ?? ""
            if !noun.isEmpty {
                return "the " + noun.trimmingCharacters(in: .punctuationCharacters)
            }
        }
        return String(localized: "the life I want")
    }

    var title: String {
        if futures.forVision == 0, futures.forAntiVision == 0 {
            return String(localized: "Day \(dayNumber). Still deciding.")
        }
        return futures.forVision >= futures.forAntiVision
            ? String(localized: "Today I voted for \(who).")
            : String(localized: "Today the old me won. Tomorrow's a new vote.")
    }

    private var total: Int {
        futures.forVision + futures.forAntiVision + futures.open
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "star.fill").foregroundStyle(Theme.Colors.star)
                Text("Day \(dayNumber)").font(.headline)
                Spacer()
                Text(date.formatted(.dateTime.weekday(.wide).month().day())).font(.meta).foregroundStyle(.secondary)
            }
            Text(title)
                .font(.system(size: 32, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Spacing.xl)
            HStack(spacing: Theme.Spacing.s) {
                ForEach(0 ..< max(total, 1), id: \.self) { index in
                    Checkbox(index < futures.forVision ? .done : .open)
                }
            }
            .padding(.top, Theme.Spacing.xl)
            HStack(spacing: Theme.Spacing.s) {
                ProgressPie(futures.needle, size: 22)
                Text("\(futures.forVision) of \(total) kept").font(.title3.weight(.semibold))
            }
            .padding(.top, Theme.Spacing.l)
            Spacer(minLength: Theme.Spacing.l)
            Rectangle().fill(Theme.Colors.separator).frame(height: 0.5)
            Text("made with Koelife").font(.meta).foregroundStyle(.secondary).padding(.top, Theme.Spacing.m)
        }
        .padding(28)
        .frame(width: 360, height: 450, alignment: .topLeading)
        .background(Theme.Colors.card, in: .rect(cornerRadius: 20, style: .continuous))
        .environment(\.colorScheme, .light)
        .environment(\.dynamicTypeSize, .large)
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
                card
                    .shadow(color: .black.opacity(0.12), radius: 18, y: 6)
                    .accessibilityElement(children: .combine)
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
            .background(Theme.Colors.well)
            .tint(Theme.Colors.accent)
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
        identity: "I am a writer who ships", dayNumber: 12, date: .now
    )
}
