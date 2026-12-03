import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Two Futures: the life you're building and the life you refuse, this week's share toward,
/// today's commitments as votes, and Your Path.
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
            List {
                Section {
                    PoleRow(
                        label: "The life you're building", color: Theme.Colors.signal,
                        text: headline(store.state.direction.vision, fallback: "Write the life you want in a reset."),
                        detail: store.state.direction.identity
                    )
                }
                Section {
                    NeedleView(week: week, days: WeekVotes.days(endingOn: store.today, in: store.state, calendar: store.calendar))
                }
                Section {
                    PoleRow(
                        label: "The life you refuse", color: Theme.Colors.away,
                        text: headline(store.state.direction.antiVision, fallback: "Write the life you refuse in a reset."),
                        detail: "", dimmed: true
                    )
                }
                PathSection(store: store, edit: { editingPath = true })
                TodayVotes(store: store, futures: today)
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Two Futures")
            .tint(Theme.Colors.signal)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Share today", systemImage: "square.and.arrow.up") { sharing = true }
                        .accessibilityIdentifier("futures.share")
                }
            }
            .sheet(isPresented: $sharing) {
                ShareSheet(card: ShareCard(
                    futures: today, identity: store.state.direction.identity, dayNumber: dayNumber, date: store.now,
                    week: WeekVotes.days(endingOn: store.today, in: store.state, calendar: store.calendar)
                ))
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

    private func headline(_ text: String, fallback: LocalizedStringResource) -> String {
        text.isEmpty ? String(localized: fallback) : ResetSession.headline(text)
    }
}

/// One pole: a 4-pt status bar, a sentence-case label, and the user's own words.
struct PoleRow: View {
    let label: LocalizedStringKey
    let color: Color
    let text: String
    let detail: String
    var dimmed = false

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 4).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                SectionLabel(label)
                Text(text).font(.userWords).foregroundStyle(dimmed ? .secondary : .primary)
                if !detail.isEmpty {
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}

/// The big number and the week strip.
struct NeedleView: View {
    let week: TwoFutures
    let days: [(label: String, vote: DayVote)]
    @ScaledMetric(relativeTo: .largeTitle) private var figureSize: CGFloat = 56

    private var percent: Int { Int((week.needle * 100).rounded()) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                Text("\(percent)%")
                    .font(.system(size: figureSize, weight: .bold).monospacedDigit())
                    .foregroundStyle(Theme.Colors.signal)
                    .contentTransition(.numericText(value: Double(percent)))
                Text("toward this week").font(.label).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("This week")
            .accessibilityValue("\(percent) percent toward the life you want: \(week.forVision) kept, \(week.forAntiVision) not")
            .accessibilityIdentifier("futures.needle")
            WeekStrip(days: days)
        }
        .padding(.vertical, Theme.Spacing.xs)
        .animation(.smooth(duration: 0.6), value: percent)
    }
}

/// Today's commitments as departures-board lines with Kept / Not today.
struct TodayVotes: View {
    let store: LifeStore
    let futures: TwoFutures

    var body: some View {
        let items = Agenda.items(for: store.today, in: store.state, calendar: store.calendar)
        Section {
            if items.isEmpty {
                Text("Nothing due today. Tell Koe what you'll do.").foregroundStyle(.secondary)
            }
            ForEach(items) { item in
                HStack(spacing: Theme.Spacing.m) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.commitment.title).font(.headline)
                        Text(item.commitment.checkInTime.description).font(.index).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: Theme.Spacing.s)
                    switch item.answeredToday {
                    case .done?: StatusPill(.kept, String(localized: "Voted toward"))
                    case .notToday?: StatusPill(.moved, String(localized: "Voted away"))
                    case .dropped?: StatusPill(.dropped, String(localized: "Dropped"))
                    case nil:
                        Button("Kept") { store.answer(.done, commitmentID: item.id, day: store.today) }
                            .buttonStyle(.bordered).buttonBorderShape(.capsule)
                        Button("Not today") { store.answer(.notToday, commitmentID: item.id, day: store.today) }
                            .buttonStyle(.borderless).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .contain)
            }
        } header: {
            Text("Today · \(Text("\(futures.forVision) of \(items.count)").font(.index)) kept")
        }
    }
}

/// Per-day votes for the current Monday-to-Sunday week.
enum WeekVotes {
    static func days(endingOn today: DayKey, in state: LifeState, calendar: Calendar) -> [(label: String, vote: DayVote)] {
        var mondayFirst = calendar
        mondayFirst.firstWeekday = 2
        let todayDate = today.date(calendar: calendar)
        let start = mondayFirst.dateInterval(of: .weekOfYear, for: todayDate)?.start ?? todayDate
        let startKey = DayKey(start, calendar: calendar)
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { offset in
            let day = startKey.adding(days: offset, calendar: calendar)
            let weekday = calendar.component(.weekday, from: day.date(calendar: calendar))
            let label = symbols[(weekday - 1) % symbols.count]
            guard day <= today else { return (label, .empty) }
            let votes = TwoFutures.on(day, in: state, calendar: calendar)
            switch (votes.forVision > 0, votes.forAntiVision > 0) {
            case (true, false): return (label, .toward)
            case (false, true): return (label, .away)
            case (true, true): return (label, .mixed)
            case (false, false): return (label, .empty)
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
