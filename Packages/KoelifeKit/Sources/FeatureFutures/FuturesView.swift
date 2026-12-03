import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Two Futures: the life you're building and the life you refuse, a needle for this week,
/// today's votes, and your Path of jumps toward the vision.
public struct FuturesView: View {
    @Bindable private var store: LifeStore
    @State private var sharing = false
    @State private var editingPath = false

    public init(store: LifeStore) {
        self.store = store
    }

    private var today: TwoFutures { TwoFutures.on(store.today, in: store.state, calendar: store.calendar) }
    private var week: TwoFutures {
        let votes = TwoFutures.week(ending: store.today, in: store.state, calendar: store.calendar)
        return TwoFutures(day: store.today, forVision: votes.forVision, forAntiVision: votes.forAntiVision, open: 0)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    visionPanel
                    needle
                    antiVisionPanel
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
                        PathSection(store: store, edit: { editingPath = true })
                        TodayVotes(store: store)
                    }
                    .padding(Theme.Spacing.xl)
                    .background(Theme.Colors.paper)
                    .foregroundStyle(Theme.Colors.paperInk)
                }
            }
            .background(Theme.Colors.paper)
            .navigationTitle("Two Futures")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Share today", systemImage: "square.and.arrow.up") { sharing = true }
                        .accessibilityIdentifier("futures.share")
                }
            }
            .sheet(isPresented: $sharing) {
                ShareSheet(card: ShareCard(futures: today, identity: store.state.direction.identity, dayNumber: dayNumber))
            }
            .sheet(isPresented: $editingPath) {
                PathEditor(store: store, existing: store.state.path)
            }
        }
    }

    private var dayNumber: Int {
        guard let started = store.state.reset?.finishedAt ?? store.state.commitments.map(\.createdAt).min() else { return 1 }
        let days = store.calendar.dateComponents([.day], from: store.calendar.startOfDay(for: started), to: store.calendar.startOfDay(for: store.now)).day ?? 0
        return days + 1
    }

    private var visionPanel: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Eyebrow("The life you're building", color: Theme.Colors.paperMuted)
            Text(headline(store.state.direction.vision, fallback: "Write the life you want in your reset."))
                .font(.display(.title2))
            if !store.state.direction.identity.isEmpty {
                Text(store.state.direction.identity).font(.subheadline.italic()).foregroundStyle(Theme.Colors.paperMuted)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 220, alignment: .bottomLeading)
        .padding(Theme.Spacing.xl)
        .background(Theme.Colors.paper)
        .foregroundStyle(Theme.Colors.paperInk)
        .accessibilityElement(children: .combine)
    }

    private var needle: some View {
        HStack(spacing: Theme.Spacing.m) {
            ProgressView(value: week.needle)
                .tint(Theme.Colors.gold)
                .accessibilityHidden(true)
            Text("\(Int((week.needle * 100).rounded()))% toward")
                .font(.subheadline.weight(.semibold).monospacedDigit())
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .frame(height: 64)
        .background(Color(red: 0.106, green: 0.102, blue: 0.094))
        .foregroundStyle(Theme.Colors.textOnInk)
        .accessibilityElement()
        .accessibilityLabel("This week")
        .accessibilityValue("\(Int((week.needle * 100).rounded())) percent toward the life you want, from \(week.forVision) kept and \(week.forAntiVision) skipped")
        .accessibilityIdentifier("futures.needle")
    }

    private var antiVisionPanel: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Eyebrow("The life you refuse")
            Text(headline(store.state.direction.antiVision, fallback: "Write the life you refuse in your reset."))
                .font(.display(.title3).italic())
                .foregroundStyle(Color(red: 0.725, green: 0.706, blue: 0.667))
        }
        .frame(maxWidth: .infinity, minHeight: 180, alignment: .topLeading)
        .padding(Theme.Spacing.xl)
        .background(Color(red: 0.078, green: 0.078, blue: 0.086))
        .accessibilityElement(children: .combine)
    }

    private func headline(_ text: String, fallback: LocalizedStringResource) -> String {
        text.isEmpty ? String(localized: fallback) : ResetSession.headline(text)
    }
}

/// Today's commitments as votes: Did it / Not today.
struct TodayVotes: View {
    let store: LifeStore

    var body: some View {
        let items = Agenda.items(for: store.today, in: store.state, calendar: store.calendar)
        let futures = TwoFutures.on(store.today, in: store.state, calendar: store.calendar)
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text("Today").font(.display(.largeTitle)).accessibilityAddTraits(.isHeader)
            Text("\(futures.forVision + futures.forAntiVision) of \(items.count) votes cast")
                .font(.subheadline).foregroundStyle(Theme.Colors.paperMuted)
            if items.isEmpty {
                Text("Nothing due today. Tell Koe what you'll do.").foregroundStyle(Theme.Colors.paperMuted)
            }
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text(item.commitment.title).font(.headline)
                    switch item.answeredToday {
                    case .done?:
                        Text("Voted for the life you want").font(.footnote.weight(.semibold)).foregroundStyle(Color(red: 0.184, green: 0.478, blue: 0.271))
                    case .notToday?:
                        Text("Voted for the life you refuse").font(.footnote.weight(.semibold)).foregroundStyle(Color(red: 0.549, green: 0.231, blue: 0.18))
                    default:
                        HStack(spacing: Theme.Spacing.s) {
                            Button("Did it") { store.answer(.done, commitmentID: item.id, day: store.today) }
                                .buttonStyle(.borderedProminent).tint(Theme.Colors.paperInk)
                            Button("Not today") { store.answer(.notToday, commitmentID: item.id, day: store.today) }
                                .buttonStyle(.bordered).tint(Theme.Colors.paperInk)
                        }
                        .controlSize(.small)
                    }
                }
                .padding(Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.white, in: .rect(cornerRadius: 16))
                .accessibilityElement(children: .contain)
            }
        }
    }
}

#Preview("Two Futures") {
    FuturesView(store: .preview())
}

#Preview("Two Futures, dark, large text") {
    FuturesView(store: .preview())
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility1)
}
