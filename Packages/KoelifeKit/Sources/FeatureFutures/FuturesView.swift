import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Two Futures, laid out like a Things list: the life you're building and the one you refuse as notes,
/// this week as progress pies, Your Path as a project, and today's commitments as to-dos.
public struct FuturesView: View {
    @Bindable private var store: LifeStore
    @State private var sharing = false
    @State private var editingPath = false
    @State private var adding = false

    public init(store: LifeStore) {
        self.store = store
    }

    private var today: TwoFutures {
        TwoFutures.on(store.today, in: store.state, calendar: store.calendar)
    }

    /// Monday through today, the same days as the chart below it.
    private var week: TwoFutures {
        var mondayFirst = store.calendar
        mondayFirst.firstWeekday = 2
        let todayDate = store.today.date(calendar: store.calendar)
        let start = mondayFirst.dateInterval(of: .weekOfYear, for: todayDate)?.start ?? todayDate
        let days = (store.calendar.dateComponents([.day], from: start, to: todayDate).day ?? 6) + 1
        let votes = TwoFutures.week(ending: store.today, in: store.state, days: days, calendar: store.calendar)
        return TwoFutures(day: store.today, forVision: votes.forVision, forAntiVision: votes.forAntiVision, open: 0)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ListTitle("Two Futures", symbol: "star.fill", color: Theme.Colors.star)

                    TwoPathsSection(store: store)

                    ListHeading("The life you're building")
                    Text(headline(store.state.direction.vision, fallback: "Write the life you want in a reset."))
                        .font(.notes)
                        .padding(.top, Theme.Spacing.s)
                    if !store.state.direction.identity.isEmpty {
                        Label(AboutYouImport.brief(store.state.direction.identity), systemImage: "star")
                            .font(.meta)
                            .foregroundStyle(.secondary)
                            .padding(.top, Theme.Spacing.xs)
                    }

                    ListHeading("This week")
                    WeekView(week: week, days: WeekVotes.days(endingOn: store.today, in: store.state, calendar: store.calendar))
                        .padding(.top, Theme.Spacing.m)

                    ListHeading("The life you refuse")
                    Label {
                        Text(headline(store.state.direction.antiVision, fallback: "Write the life you refuse in a reset."))
                    } icon: {
                        Image(systemName: "moon.fill").foregroundStyle(Theme.Colors.evening)
                    }
                    .font(.notes)
                    .foregroundStyle(.secondary)
                    .padding(.top, Theme.Spacing.s)

                    ListHeading("Your Path")
                    PathProjectRow(store: store, edit: { editingPath = true })

                    TodayVotes(store: store, futures: today)
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.bottom, 96)
            }
            .background(Theme.Colors.ground)
            .tint(Theme.Colors.accent)
            .overlay(alignment: .bottomTrailing) {
                MagicPlus("New commitment") { adding = true }
                    .padding(Theme.Spacing.xl)
                    .accessibilityIdentifier("futures.add")
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Share today", systemImage: "square.and.arrow.up") { sharing = true }
                        .accessibilityIdentifier("futures.share")
                }
            }
            .navigationDestination(for: PathRoute.self) { _ in PathDetailView(store: store, edit: { editingPath = true }) }
            .sheet(isPresented: $sharing) {
                ShareSheet(card: ShareCard(futures: today, identity: store.state.direction.identity, dayNumber: dayNumber, date: store.now))
            }
            .sheet(isPresented: $editingPath) {
                PathEditor(store: store, existing: store.state.path)
            }
            .sheet(isPresented: $adding) {
                NewCommitmentSheet(store: store)
            }
        }
    }

    private var dayNumber: Int {
        guard let started = store.state.reset?.finishedAt ?? store.state.commitments.map(\.createdAt).min() else { return 1 }
        let days = store.calendar.dateComponents(
            [.day],
            from: store.calendar.startOfDay(for: started),
            to: store.calendar.startOfDay(for: store.now)
        ).day ?? 0
        return days + 1
    }

    private func headline(_ text: String, fallback: LocalizedStringResource) -> String {
        // One short line: the full answer lives in the reset and the import, not on this screen.
        text.isEmpty ? String(localized: fallback) : AboutYouImport.brief(text)
    }
}

/// "71% toward" with a big pie, then one small pie per day.
struct WeekView: View {
    let week: TwoFutures
    let days: [(label: String, share: Double?)]

    private var isEmpty: Bool {
        week.forVision + week.forAntiVision == 0
    }

    private var percent: Int {
        Int((week.needle * 100).rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.m) {
                // No answers yet is an empty pie, not a half-full one.
                ProgressPie(isEmpty ? 0 : week.needle, size: 40)
                VStack(alignment: .leading, spacing: 0) {
                    if isEmpty {
                        Text("No check-ins yet").font(.title2.bold())
                        Text("Answer Koe's first check-in to start the week.").font(.meta).foregroundStyle(.secondary)
                    } else {
                        Text("\(percent)% toward").font(.title2.bold().monospacedDigit())
                            .contentTransition(.numericText(value: Double(percent)))
                        Text("\(week.forVision) kept · \(week.forAntiVision) moved").font(.meta).foregroundStyle(.secondary)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("This week")
            .accessibilityValue(
                isEmpty
                    ? String(localized: "No check-ins yet")
                    : String(localized: "\(percent) percent toward the life you want: \(week.forVision) kept, \(week.forAntiVision) moved")
            )
            .accessibilityIdentifier("futures.needle")
            HStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    VStack(spacing: Theme.Spacing.xs) {
                        if let share = day.share {
                            ProgressPie(share, size: 20)
                        } else {
                            Circle().strokeBorder(Theme.Colors.checkboxStroke, style: StrokeStyle(lineWidth: 1.5, dash: [2, 3]))
                                .frame(width: 20, height: 20)
                        }
                        Text(day.label).font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement()
                    .accessibilityLabel(day.label)
                    .accessibilityValue(day.share.map { "\(Int(($0 * 100).rounded())) percent toward" } ?? String(localized: "No votes"))
                }
            }
        }
        .animation(.smooth(duration: 0.6), value: percent)
    }
}

/// Today's commitments as to-dos: tap the box to keep it, or move it to tomorrow.
struct TodayVotes: View {
    let store: LifeStore
    let futures: TwoFutures

    var body: some View {
        let items = Agenda.items(for: store.today, in: store.state, calendar: store.calendar)
        ListHeading("Today") {
            // Same population as the votes: finished one-offs leave the agenda but still count today.
            Text("\(futures.forVision) of \(futures.forVision + futures.forAntiVision + futures.open)")
                .font(.meta).foregroundStyle(.secondary)
        }
        if items.isEmpty {
            Text("Nothing due today. Tap + to add what you'll do.").font(.notes).foregroundStyle(.secondary).padding(.top, Theme.Spacing.s)
        }
        ForEach(items) { item in
            let state: CheckState = item.answeredToday == .done ? .done : item.answeredToday == .dropped ? .cancelled : .open
            HStack(alignment: .top) {
                TodoRow(
                    item.commitment.title,
                    state: state,
                    toggle: state == .open ? { store.answer(.done, commitmentID: item.id, day: store.today) } : nil
                ) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Tag(item.commitment.checkInTime.description, symbol: "bell")
                        if item.isOverdue {
                            Tag(String(localized: "Overdue"), symbol: "flag.fill", color: Theme.Colors.deadline)
                        }
                        if item.answeredToday == .notToday {
                            Tag(
                                String(localized: "Tomorrow"),
                                symbol: "calendar",
                                color: Theme.Colors.someday
                            )
                        }
                    }
                }
                if state == .open, item.answeredToday == nil {
                    Button("Tomorrow", systemImage: "calendar") { store.answer(.notToday, commitmentID: item.id, day: store.today) }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(Theme.Colors.someday)
                        .frame(minWidth: 44, minHeight: 44)
                        .accessibilityLabel("Move \(item.commitment.title) to tomorrow")
                }
            }
        }
    }
}

/// Per-day share of the day's commitments kept (open ones count against it) for the current Monday-to-Sunday week (nil = nothing yet).
enum WeekVotes {
    static func days(endingOn today: DayKey, in state: LifeState, calendar: Calendar) -> [(label: String, share: Double?)] {
        var mondayFirst = calendar
        mondayFirst.firstWeekday = 2
        let todayDate = today.date(calendar: calendar)
        let start = mondayFirst.dateInterval(of: .weekOfYear, for: todayDate)?.start ?? todayDate
        let startKey = DayKey(start, calendar: calendar)
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0 ..< 7).map { offset in
            let day = startKey.adding(days: offset, calendar: calendar)
            let weekday = calendar.component(.weekday, from: day.date(calendar: calendar))
            let label = symbols[(weekday - 1) % symbols.count]
            guard day <= today else { return (label, nil) }
            return (label, TwoFutures.on(day, in: state, calendar: calendar).kept)
        }
    }
}

/// Magic Plus: say a new commitment in plain words; Koe parses it.
struct NewCommitmentSheet: View {
    let store: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                // An empty vertical TextField has no text baseline, so align tops and nudge the box
                // down to the first line's middle.
                HStack(alignment: .top, spacing: Theme.Spacing.m) {
                    Checkbox(.open).padding(.top, 1)
                    TextField("Apply to Stripe by Friday at 6pm", text: $text, axis: .vertical)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit(save)
                        .accessibilityIdentifier("add.text")
                }
                Text("Say when, like \"every weekday at 7am\" or \"by Friday\". Koe will check in then.")
                    .font(.meta).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(Theme.Spacing.xl)
            .navigationTitle("New commitment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: save).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium])
        .tint(Theme.Colors.accent)
    }

    private func save() {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        Task { await store.addCommitment(value) }
        dismiss()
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
