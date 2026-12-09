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

    /// More than a year in, the chart shows the last year and the start is off the left edge.
    private var isTruncated: Bool {
        (drift.days.first?.day ?? drift.startedOn) > drift.startedOn
    }

    private var leadIn: Date {
        let first = drift.days.first?.day ?? drift.startedOn
        return first.adding(days: isTruncated ? -1 : -Self.leadInDays, calendar: calendar).date(calendar: calendar)
    }

    /// Starts the day before the first shown day at the score carried into it: zero on day one, so
    /// the line visibly leaves autopilot.
    private var record: [Point] {
        guard let first = drift.days.first else { return [] }
        let dayBefore = first.day.adding(days: -1, calendar: calendar).date(calendar: calendar)
        let before = Point(date: dayBefore, value: Double(first.total - first.net))
        return [before] + drift.days.map { Point(date: $0.day.date(calendar: calendar), value: Double($0.total)) }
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
            if !isTruncated {
                PointMark(x: .value("Date", start), y: .value("Points", 0))
                    .symbol {
                        Circle().strokeBorder(ink, lineWidth: 2).background(Circle().fill(Theme.Colors.card)).frame(width: 9, height: 9)
                    }
                    // Below and to the right of the dot, clear of it.
                    .annotation(position: .bottomTrailing, alignment: .topLeading, spacing: 6) {
                        Text("You left \(start.formatted(.dateTime.month(.abbreviated).day()))")
                            .font(.caption2.weight(.semibold)).foregroundStyle(ink)
                    }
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
        // Everything on the left: the floating + sits over the right edge of the list.
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(title).font(.row.weight(.semibold)).lineLimit(2)
            Text(detail).font(.meta.weight(.semibold).monospacedDigit())
                .foregroundStyle(urgent ? Theme.Colors.deadline : .secondary)
            ProgressView(value: min(max(progress, 0), 1))
                .tint(Theme.Colors.accent)
                .padding(.trailing, 72)
        }
        .accessibilityElement(children: .combine)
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
