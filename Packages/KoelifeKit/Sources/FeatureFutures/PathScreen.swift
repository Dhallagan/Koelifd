import Charts
import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Path: how far you've moved off autopilot, your days as a week of to-dos, and your goals.
/// What you're working toward lives in its own tab (`TwoFuturesView`). Nothing here is for sharing.
public struct PathScreen: View {
    @Bindable private var store: LifeStore
    @State private var editingPath = false
    @State private var adding = false
    @State private var selected: DayKey?

    public init(store: LifeStore) {
        self.store = store
    }

    private var day: DayKey {
        selected ?? store.today
    }

    private var drift: Drift? {
        Drift.make(store.state, today: store.today, calendar: store.calendar)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ListTitle("Your path", symbol: "point.topleft.down.to.point.bottomright.curvepath", color: Theme.Colors.star)

                    if let drift {
                        DriftSection(drift: drift, destination: destination, autopilot: autopilot, calendar: store.calendar)
                    } else {
                        Text("Your line starts with your first commitment.")
                            .font(.notes).foregroundStyle(.secondary).padding(.top, Theme.Spacing.s)
                    }

                    WeekStrip(store: store, drift: drift, selected: day) { selected = $0 }
                        .padding(.top, Theme.Spacing.xl)
                    DayTodos(store: store, day: day)

                    GoalBars(store: store)

                    ListHeading("Your Path")
                    PathProjectRow(store: store, edit: { editingPath = true })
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
            .navigationDestination(for: PathRoute.self) { _ in PathDetailView(store: store, edit: { editingPath = true }) }
            .sheet(isPresented: $editingPath) {
                PathEditor(store: store, existing: store.state.path)
            }
            .sheet(isPresented: $adding) {
                NewCommitmentSheet(store: store)
            }
        }
    }

    /// The far end of the new line: your path's destination, else the life you want, in one line.
    private var destination: String {
        let path = store.state.path?.destination ?? ""
        let text = path.isEmpty ? store.state.direction.vision : path
        return text.isEmpty ? String(localized: "New you") : AboutYouImport.brief(text)
    }

    private var autopilot: String {
        let text = store.state.direction.antiVision
        return text.isEmpty ? String(localized: "Autopilot") : AboutYouImport.brief(text)
    }
}

/// "+27 off autopilot", on track 6 of 7 days, and the line leaving autopilot on the day you started.
struct DriftSection: View {
    let drift: Drift
    let destination: String
    let autopilot: String
    let calendar: Calendar

    private var headline: String {
        switch drift.score {
        case 0: String(localized: "On the autopilot line")
        case 1...: String(localized: "+\(drift.score) off autopilot")
        default: String(localized: "\(-drift.score) behind autopilot")
        }
    }

    var body: some View {
        let week = drift.onTrackThisWeek
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(headline).font(.title2.bold().monospacedDigit())
            Text("On track \(week.on) of \(week.of) days").font(.meta).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("path.drift")
        .padding(.top, Theme.Spacing.s)

        DriftChart(drift: drift, destination: destination, autopilot: autopilot, calendar: calendar)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .frame(height: 200)
            .padding(Theme.Spacing.m)
            .background(Theme.Colors.card, in: .rect(cornerRadius: Theme.Radius.card))
            .padding(.top, Theme.Spacing.m)
            .accessibilityElement()
            .accessibilityLabel("Your line against autopilot")
            .accessibilityValue(
                String(localized: "Started \(drift.startedOn.date(calendar: calendar).formatted(.dateTime.month().day())). \(headline).")
            )
    }
}

/// Your record leaving the flat autopilot line, slips in red, and a dotted line at your recent pace.
struct DriftChart: View {
    let drift: Drift
    let destination: String
    let autopilot: String
    let calendar: Calendar

    private let ink = Theme.Colors.accent
    private let gray = Theme.Colors.someday
    private static let aheadDays = 21
    private static let leadInDays = 4

    private struct Point: Identifiable {
        let date: Date
        let value: Double
        var id: Date {
            date
        }
    }

    private var start: Date {
        drift.startedOn.date(calendar: calendar)
    }

    private var today: Date {
        drift.today.date(calendar: calendar)
    }

    private var end: Date {
        drift.today.adding(days: Self.aheadDays, calendar: calendar).date(calendar: calendar)
    }

    private var leadIn: Date {
        drift.startedOn.adding(days: -Self.leadInDays, calendar: calendar).date(calendar: calendar)
    }

    /// Starts at zero the day before you started, so the line visibly leaves autopilot.
    private var record: [Point] {
        let first = drift.days.first.map { $0.day.adding(days: -1, calendar: calendar).date(calendar: calendar) } ?? start
        return [Point(date: first, value: 0)] + drift.days.map { Point(date: $0.day.date(calendar: calendar), value: Double($0.total)) }
    }

    private var slips: [Point] {
        drift.days.filter(\.isSlip).map { Point(date: $0.day.date(calendar: calendar), value: Double($0.total)) }
    }

    var body: some View {
        Chart {
            ForEach(record) { point in
                AreaMark(x: .value("Date", point.date), yStart: .value("Autopilot", 0), yEnd: .value("You", point.value))
                    .foregroundStyle(ink.opacity(0.07))
            }
            LineMark(x: .value("Date", leadIn), y: .value("Points", 0), series: .value("Line", "Autopilot"))
                .foregroundStyle(gray)
                .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 4]))
            LineMark(x: .value("Date", end), y: .value("Points", 0), series: .value("Line", "Autopilot"))
                .foregroundStyle(gray)
                .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 4]))
                .annotation(position: .bottom, alignment: .trailing, spacing: 2) {
                    Text(autopilot).font(.caption2).foregroundStyle(gray).lineLimit(1)
                }
            ForEach(record) { point in
                LineMark(x: .value("Date", point.date), y: .value("Points", point.value), series: .value("Line", "You"))
                    .foregroundStyle(ink)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            LineMark(x: .value("Date", today), y: .value("Points", Double(drift.score)), series: .value("Line", "Ahead"))
                .foregroundStyle(ink)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 6]))
            LineMark(
                x: .value("Date", end), y: .value("Points", drift.projected(daysAhead: Self.aheadDays)), series: .value("Line", "Ahead")
            )
            .foregroundStyle(ink)
            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 6]))
            .annotation(position: .top, alignment: .trailing, spacing: 2) {
                Text(destination).font(.caption2.weight(.semibold)).foregroundStyle(ink).lineLimit(1)
            }
            PointMark(x: .value("Date", start), y: .value("Points", 0))
                .symbol { Circle().strokeBorder(ink, lineWidth: 2).background(Circle().fill(Theme.Colors.card)).frame(width: 9, height: 9) }
                .annotation(position: .bottom, alignment: .leading, spacing: 4) {
                    Text("You left \(start.formatted(.dateTime.month(.abbreviated).day()))")
                        .font(.caption2.weight(.semibold)).foregroundStyle(ink)
                }
            ForEach(slips) { point in
                PointMark(x: .value("Date", point.date), y: .value("Points", point.value))
                    .foregroundStyle(Theme.Colors.deadline)
                    .symbolSize(30)
            }
            PointMark(x: .value("Date", today), y: .value("Points", Double(drift.score)))
                .foregroundStyle(ink)
                .symbolSize(60)
            RuleMark(x: .value("Today", today))
                .foregroundStyle(ink.opacity(0.2))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .annotation(position: .top, alignment: .leading, spacing: 2) {
                    Text("Today").font(.caption2.weight(.semibold)).foregroundStyle(gray)
                }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartXScale(domain: leadIn ... end)
        .chartYScale(domain: yDomain)
    }

    private var yDomain: ClosedRange<Double> {
        let values = drift.days.map { Double($0.total) } + [0, drift.projected(daysAhead: Self.aheadDays)]
        let low = min(values.min() ?? 0, -2)
        let high = max(values.max() ?? 0, 4)
        let pad = (high - low) * 0.15
        return (low - pad) ... (high + pad)
    }
}

/// A Monday-to-Sunday week you can page through. Each day shows how it went: a pie for what was
/// kept, red for a slip, an empty ring for days still ahead.
struct WeekStrip: View {
    let store: LifeStore
    let drift: Drift?
    let selected: DayKey
    let select: (DayKey) -> Void

    private var monday: DayKey {
        var mondayFirst = store.calendar
        mondayFirst.firstWeekday = 2
        let date = selected.date(calendar: store.calendar)
        return DayKey(mondayFirst.dateInterval(of: .weekOfYear, for: date)?.start ?? date, calendar: store.calendar)
    }

    var body: some View {
        let days = (0 ..< 7).map { monday.adding(days: $0, calendar: store.calendar) }
        VStack(spacing: Theme.Spacing.s) {
            HStack {
                Text(selected.date(calendar: store.calendar).formatted(.dateTime.month(.wide)))
                    .font(.heading).foregroundStyle(.secondary)
                Spacer()
                Button("Previous week", systemImage: "chevron.left") { select(selected.adding(days: -7, calendar: store.calendar)) }
                    .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("path.week.previous")
                Button("Next week", systemImage: "chevron.right") { select(selected.adding(days: 7, calendar: store.calendar)) }
                    .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("path.week.next")
            }
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    dayButton(day)
                }
            }
        }
    }

    private func dayButton(_ day: DayKey) -> some View {
        let date = day.date(calendar: store.calendar)
        let isSelected = day == selected
        let isToday = day == store.today
        let slip = drift?.days.first { $0.day == day }?.isSlip ?? false
        let share = day <= store.today ? TwoFutures.on(day, in: store.state, calendar: store.calendar).kept : nil
        return Button { select(day) } label: {
            VStack(spacing: Theme.Spacing.xs) {
                Text(date.formatted(.dateTime.weekday(.narrow))).font(.caption2)
                Text(date.formatted(.dateTime.day())).font(.body.weight(isToday ? .bold : .semibold).monospacedDigit())
                Group {
                    if slip {
                        Circle().fill(Theme.Colors.deadline)
                    } else if let share {
                        ProgressPie(share, color: isSelected ? Theme.Colors.onAccent : Theme.Colors.accent, size: 8)
                    } else {
                        Circle().strokeBorder(isSelected ? Theme.Colors.onAccent : Theme.Colors.checkboxStroke, lineWidth: 1.5)
                    }
                }
                .frame(width: 8, height: 8)
            }
            .foregroundStyle(isSelected ? Theme.Colors.onAccent : isToday ? Theme.Colors.accent : .secondary)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(isSelected ? Theme.Colors.accent : .clear, in: .rect(cornerRadius: 14))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).month().day()))
        .accessibilityValue(slip ? String(localized: "Slipped") : share.map { "\(Int(($0 * 100).rounded())) percent kept" } ?? "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("path.day.\(day.description)")
    }
}

/// The selected day's to-dos. Today you can check them off; past days show what happened; days
/// ahead show what's coming.
struct DayTodos: View {
    let store: LifeStore
    let day: DayKey

    var body: some View {
        if day == store.today {
            TodayVotes(store: store, futures: TwoFutures.on(day, in: store.state, calendar: store.calendar))
        } else if day < store.today {
            pastDay
        } else {
            futureDay
        }
    }

    @ViewBuilder private var pastDay: some View {
        let answered = store.state.commitments.compactMap { commitment in
            commitment.checkIn(on: day).map { (commitment, $0.outcome) }
        }
        let missed = Agenda.items(for: day, in: store.state, calendar: store.calendar).filter { $0.answeredToday == nil }
        ListHeading(heading)
        if answered.isEmpty, missed.isEmpty {
            Text("Nothing was due.").font(.notes).foregroundStyle(.secondary).padding(.top, Theme.Spacing.s)
        }
        ForEach(answered, id: \.0.id) { entry in
            let outcome = entry.1
            TodoRow(entry.0.title, state: outcome == .done ? .done : .cancelled) {
                if outcome == .notToday {
                    Tag(String(localized: "Moved"), symbol: "calendar", color: Theme.Colors.someday)
                } else if outcome == .dropped {
                    Tag(String(localized: "Dropped"), symbol: "xmark", color: Theme.Colors.someday)
                }
            }
        }
        ForEach(missed) { item in
            TodoRow(item.commitment.title, state: .open) {
                Tag(String(localized: "Missed"), symbol: "flag.fill", color: Theme.Colors.deadline)
            }
        }
    }

    @ViewBuilder private var futureDay: some View {
        let items = Agenda.items(for: day, in: store.state, calendar: store.calendar)
        ListHeading(heading)
        if items.isEmpty {
            Text("Nothing due yet.").font(.notes).foregroundStyle(.secondary).padding(.top, Theme.Spacing.s)
        }
        ForEach(items) { item in
            TodoRow(item.commitment.title, state: .open) {
                Tag(item.commitment.checkInTime.description, symbol: "bell")
            }
        }
    }

    private var heading: LocalizedStringKey {
        "\(day.date(calendar: store.calendar).formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))"
    }
}

/// The boss fight and the year's goal as progress bars.
struct GoalBars: View {
    let store: LifeStore

    var body: some View {
        let boss = store.state.koe.game.boss
        let yearGoal = store.state.direction.yearGoal
        if boss != nil || !yearGoal.isEmpty {
            ListHeading("Goals")
            VStack(spacing: Theme.Spacing.m) {
                if let boss {
                    let record = GameRules.daysHit(boss, in: store.state, through: store.today, calendar: store.calendar)
                    let left = GameRules.daysLeft(boss, today: store.today, calendar: store.calendar)
                    GoalBar(
                        title: boss.title,
                        progress: record.elapsed == 0 ? 0 : Double(record.hit) / Double(record.elapsed),
                        detail: String(localized: "\(left) days left"),
                        urgent: true
                    )
                    .accessibilityIdentifier("path.goal.boss")
                }
                if !yearGoal.isEmpty {
                    let path = store.state.path
                    let progress = path.map { $0.jumps.isEmpty ? 0 : Double($0.doneCount) / Double($0.jumps.count) } ?? 0
                    GoalBar(
                        title: AboutYouImport.brief(yearGoal),
                        progress: progress,
                        detail: "\(Int((progress * 100).rounded()))%",
                        urgent: false
                    )
                    .accessibilityIdentifier("path.goal.year")
                }
            }
            .padding(.top, Theme.Spacing.m)
        }
    }
}

struct GoalBar: View {
    let title: String
    let progress: Double
    let detail: String
    let urgent: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.row.weight(.semibold)).lineLimit(2)
                Spacer()
                Text(detail).font(.meta.weight(.semibold).monospacedDigit())
                    .foregroundStyle(urgent ? Theme.Colors.deadline : .secondary)
            }
            ProgressView(value: min(max(progress, 0), 1))
                .tint(Theme.Colors.accent)
        }
        .accessibilityElement(children: .combine)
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

#Preview("Path") {
    PathScreen(store: .preview())
}

#Preview("Path, dark, large text") {
    PathScreen(store: .preview())
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility1)
}

#Preview("Path, nothing yet") {
    PathScreen(store: .seeded({ var state = LifeState(); state.settings.onboardingDone = true; return state }()))
}
