import Core
import DesignSystem
import SwiftUI

/// The evening card worth posting: "Today I voted for the writer."
struct ShareCard: View {
    let futures: TwoFutures
    let identity: String
    let dayNumber: Int

    /// "I am a writer who ships" → "the writer who ships". Falls back to "the life I want".
    var who: String {
        let trimmed = identity.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()
        for prefix in ["i am a ", "i am an ", "i'm a ", "i'm an "] where lower.hasPrefix(prefix) {
            let rest = trimmed.dropFirst(prefix.count)
            let short = rest.split(separator: ",").first.map(String.init) ?? String(rest)
            return "the " + short.trimmingCharacters(in: .punctuationCharacters)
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
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            Eyebrow("\(Date.now.formatted(.dateTime.month(.abbreviated).day())) · Day \(dayNumber)")
            Text(title)
                .font(.display(.largeTitle))
                .foregroundStyle(Theme.Colors.paper)
                .fixedSize(horizontal: false, vertical: true)
            FuturesBar(forVision: futures.forVision, forAntiVision: futures.forAntiVision, height: 52)
            HStack {
                Text("\(futures.forVision) for the life I want")
                Spacer()
                Text("\(futures.forAntiVision) for the one I refuse")
            }
            .font(.footnote)
            .foregroundStyle(Theme.Colors.mutedOnInk)
            Spacer(minLength: Theme.Spacing.xl)
            Text("made with Koelife").font(.caption).foregroundStyle(Theme.Colors.mutedOnInk)
        }
        .padding(28)
        .frame(width: 360, height: 450, alignment: .topLeading)
        .background(Color(red: 0.078, green: 0.078, blue: 0.086))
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
                    .clipShape(.rect(cornerRadius: Theme.Radius.card))
                    .shadow(radius: 20, y: 10)
                    .accessibilityElement(children: .combine)
                if let image = rendered() {
                    ShareLink(item: image, preview: SharePreview(card.title, image: image)) {
                        Label("Share today", systemImage: "square.and.arrow.up").frame(maxWidth: 280)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.Colors.gold)
                    .controlSize(.large)
                    .accessibilityIdentifier("share.link")
                }
                Text("Only the card is shared. Your answers stay on this iPhone.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
    }

    @MainActor
    private func rendered() -> Image? {
        let renderer = ImageRenderer(content: card)
        renderer.scale = displayScale
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}

#Preview("Share card") {
    ShareCard(futures: TwoFutures(day: DayKey(.now), forVision: 3, forAntiVision: 1, open: 0), identity: "I am a writer who ships", dayNumber: 12)
}
