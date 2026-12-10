import Charts
import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Path: how far you've moved off autopilot, your week as a strip of days with that day's to-dos,
/// and your goals as bars. Built to the three-tab mock (`docs/design/0006-path-and-koe.md`): no
/// cards, no tags, one line per thing. What you're working toward lives in Two Futures.
public struct PathScreen: View {
    @Bindable private var store: LifeStore
    @State private var selected: DayKey?
    /// The mock's page title: 25 pt bold, scaling with Dynamic Type like .title.
    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 25

    public init(store: LifeStore) {
        self.store = store
    }

    private var day: DayKey {
        selected ?? store.today
    }

    public var body: some View {
        let drift = Drift.make(store.state, today: store.today, calendar: store.calendar)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Your path").font(.system(size: titleSize, weight: .bold))
                                .accessibilityAddTraits(.isHeader)
                            Spacer(minLength: Theme.Spacing.s)
                            Text(verbatim: "\u{1F525} \(bestStreak)")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .padding(.horizontal, Theme.Spacing.s)
                                .padding(.vertical, Theme.Spacing.xs)
                                .background(Theme.Colors.well, in: .capsule)
                                .accessibilityLabel("Best streak, \(bestStreak) days")
                                .accessibilityIdentifier("path.streak")
                        }
                        if let drift {
                            let week = drift.onTrackThisWeek
                            Text("On the new line \(week.on) of \(week.of) days")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, Theme.Spacing.s)

                    if let drift {
                        DriftChart(drift: drift, destination: destination, calendar: store.calendar)
                            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                            .frame(height: 150)
                            .padding(.top, Theme.Spacing.xxl)
                            .accessibilityElement()
                            .accessibilityLabel("Your line against autopilot")
                            .accessibilityValue(DriftChart.summary(drift, calendar: store.calendar))
                            .accessibilityIdentifier("path.drift")
                    } else {
                        Text("Your line starts with your first commitment.")
                            .font(.subheadline).foregroundStyle(.secondary).padding(.top, Theme.Spacing.m)
                    }

                    WeekStrip(store: store, drift: drift, selected: day) { selected = $0 }
                        .padding(.top, Theme.Spacing.l)
                    DayTodos(store: store, day: day)
                        .padding(.top, Theme.Spacing.xs)

                    GoalBars(store: store)
                        .padding(.top, Theme.Spacing.l)
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.bottom, Theme.Spacing.xxl)
            }
            .background(Theme.Colors.ground)
            .statusBarBackground(Theme.Colors.ground)
            .tint(Theme.Colors.accent)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// The longest run of days in a row among what you're keeping now.
    private var bestStreak: Int {
        store.state.commitments
            .filter { $0.status == .active }
            .map { Agenda.streak($0, today: store.today, calendar: store.calendar) }
            .max() ?? 0
    }

    /// The far end of the new line: your path's destination, else the year goal, in a few words.
    private var destination: String {
        let path = store.state.path?.destination ?? ""
        let text = path.isEmpty ? store.state.direction.yearGoal : path
        return text.isEmpty ? String(localized: "New you") : ShortName.make(text)
    }
}

/// Your record leaving the flat autopilot line, slips in red, and a dotted line at your recent pace
/// to where you're going. Ink on paper, no card; the shaded gap is what you've kept.
struct DriftChart: View {
    let drift: Drift
    let destination: String
    let calendar: Calendar

    private let ink = Theme.Colors.accent
    private let gray = Theme.Colors.someday
    private static let aheadDays = 21
    private static let leadInDays = 5

    private struct Point: Identifiable {
        let date: Date
        let value: Double
        var id: Date {
            date
        }
    }

    /// "+4 off autopilot", "On the autopilot line", "2 behind autopilot".
    static func headline(_ score: Int) -> String {
        switch score {
        case 0: String(localized: "On the autopilot line")
        case 1...: String(localized: "\(score) pts off autopilot")
        default: String(localized: "\(-score) pts behind autopilot")
        }
    }

    static func summary(_ drift: Drift, calendar: Calendar) -> String {
        let started = drift.startedOn.date(calendar: calendar).formatted(.dateTime.month().day())
        return String(localized: "Started \(started). \(headline(drift.score)).")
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

    /// Where the dotted new line ends: your pace if it climbs, otherwise a few points above where you
    /// are now, so the line always points at the destination instead of down when you're behind.
    private var projected: Double {
        max(drift.projected(daysAhead: Self.aheadDays), Double(max(drift.score, 0) + 4))
    }

    /// Whether the record dips below autopilot, so start labels go above the line instead of below.
    private var dipsBelow: Bool {
        drift.days.contains { $0.total < 0 }
    }

    /// More than a year in, the chart shows the last year and the start is off the left edge.
    private var isTruncated: Bool {
        (drift.days.first?.day ?? drift.startedOn) > drift.startedOn
    }

    private var leadIn: Date {
        let first = drift.days.first?.day ?? drift.startedOn
        return first.adding(days: isTruncated ? -1 : -Self.leadInDays, calendar: calendar).date(calendar: calendar)
    }

    /// From the lead-in on autopilot, through your record, to today. Starts at the score carried into
    /// the first shown day: zero on day one, so the line visibly leaves autopilot.
    private var record: [Point] {
        guard let first = drift.days.first else { return [] }
        let carried = Double(first.total - first.net)
        let dayBefore = first.day.adding(days: -1, calendar: calendar).date(calendar: calendar)
        var points = isTruncated ? [] : [Point(date: leadIn, value: 0)]
        points.append(Point(date: dayBefore, value: carried))
        points += drift.days.map { Point(date: $0.day.date(calendar: calendar), value: Double($0.total)) }
        return points
    }

    private var labelledSlip: Date? {
        guard let last = slips.last?.date else { return nil }
        let fromStart = calendar.dateComponents([.day], from: start, to: last).day ?? 0
        let toToday = calendar.dateComponents([.day], from: last, to: today).day ?? 0
        return (isTruncated || fromStart >= 4) && toToday >= 3 ? last : nil
    }

    private var slips: [Point] {
        drift.days.filter(\.isSlip).map { Point(date: $0.day.date(calendar: calendar), value: Double($0.total)) }
    }

    var body: some View {
        Chart {
            // The gap: what you've kept so far, and what your pace adds.
            ForEach(record + [Point(date: end, value: projected)]) { point in
                AreaMark(x: .value("Date", point.date), yStart: .value("Autopilot", 0), yEnd: .value("You", point.value))
                    .foregroundStyle(ink.opacity(0.06))
                    .interpolationMethod(.linear)
            }
            autopilotLine
            ForEach(record) { point in
                LineMark(x: .value("Date", point.date), y: .value("Points", point.value), series: .value("Line", "You"))
                    .foregroundStyle(ink)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            aheadLine
            if !isTruncated {
                PointMark(x: .value("Date", start), y: .value("Points", 0))
                    .symbol {
                        Circle().strokeBorder(ink, lineWidth: 2).background(Circle().fill(Theme.Colors.ground)).frame(width: 10, height: 10)
                    }
                    .annotation(position: dipsBelow ? .top : .bottom, alignment: .leading, spacing: 6) {
                        Text("Left \(start.formatted(.dateTime.month(.abbreviated).day()))")
                            .font(.caption2).foregroundStyle(gray)
                    }
            }
            ForEach(slips) { point in
                PointMark(x: .value("Date", point.date), y: .value("Points", point.value))
                    .foregroundStyle(Theme.Colors.deadline)
                    .symbolSize(28)
                    .annotation(position: .topLeading, alignment: .trailing, spacing: 2) {
                        // Only the latest slip gets words ("Sun slip"), and only clear of the start and
                        // today labels; the rest are dots.
                        if point.id == labelledSlip {
                            Text("\(point.date.formatted(.dateTime.weekday(.abbreviated))) slip")
                                .font(.caption2).foregroundStyle(Theme.Colors.deadline)
                        }
                    }
            }
            RuleMark(x: .value("Today", today))
                .foregroundStyle(Theme.Colors.checkboxStroke.opacity(0.6))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .annotation(position: .top, alignment: .leading, spacing: 2) {
                    Text("TODAY").font(.caption2.weight(.semibold)).foregroundStyle(gray)
                }
            PointMark(x: .value("Date", today), y: .value("Points", Double(drift.score)))
                .foregroundStyle(ink)
                .symbolSize(70)
                .annotation(
                    // Below the dot either way: under the dotted line when ahead, away from the dashed
                    // autopilot line when behind.
                    position: .bottomTrailing, alignment: .leading, spacing: 4,
                    overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
                ) {
                    Text(Self.headline(drift.score)).font(.caption.weight(.bold)).foregroundStyle(ink)
                }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartXScale(domain: leadIn ... end)
        .chartYScale(domain: yDomain)
    }

    @ChartContentBuilder private var autopilotLine: some ChartContent {
        LineMark(x: .value("Date", leadIn), y: .value("Points", 0), series: .value("Line", "Autopilot"))
            .foregroundStyle(gray)
            .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 5]))
        LineMark(x: .value("Date", end), y: .value("Points", 0), series: .value("Line", "Autopilot"))
            .foregroundStyle(gray)
            .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 5]))
        PointMark(x: .value("Date", end), y: .value("Points", 0))
            .symbol {
                Circle().strokeBorder(gray, lineWidth: 2).background(Circle().fill(Theme.Colors.ground)).frame(width: 9, height: 9)
            }
            .annotation(
                position: dipsBelow ? .top : .bottom, alignment: .trailing, spacing: 4,
                overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
            ) {
                Text("Autopilot").font(.caption2).foregroundStyle(gray)
            }
    }

    @ChartContentBuilder private var aheadLine: some ChartContent {
        LineMark(x: .value("Date", today), y: .value("Points", Double(drift.score)), series: .value("Line", "Ahead"))
            .foregroundStyle(ink)
            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 6]))
        LineMark(x: .value("Date", end), y: .value("Points", projected), series: .value("Line", "Ahead"))
            .foregroundStyle(ink)
            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 6]))
        PointMark(x: .value("Date", end), y: .value("Points", projected))
            .symbol { RoundedRectangle(cornerRadius: 3).fill(ink).frame(width: 11, height: 11) }
            .annotation(
                position: .top, alignment: .trailing, spacing: 4,
                overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
            ) {
                Text(destination).font(.caption.weight(.bold)).foregroundStyle(ink).lineLimit(1)
            }
    }

    /// Room above and below for the labels; autopilot (zero) always in view.
    private var yDomain: ClosedRange<Double> {
        let values = drift.days.map { Double($0.total) } + [0, projected]
        let low = min(values.min() ?? 0, 0)
        let high = max(values.max() ?? 0, 3)
        let pad = max((high - low) * 0.22, 1.5)
        return (low - pad) ... (high + pad)
    }
}

/// The boss fight and the year's goal: name, a thin bar, and one number.
struct GoalBars: View {
    let store: LifeStore

    var body: some View {
        let boss = store.state.koe.game.boss
        let yearGoal = store.state.direction.yearGoal
        if boss != nil || !yearGoal.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                Hairline()
                if !yearGoal.isEmpty {
                    let path = store.state.path
                    let progress = path.map { $0.jumps.isEmpty ? 0 : Double($0.doneCount) / Double($0.jumps.count) } ?? 0
                    GoalBar(
                        title: ShortName.make(yearGoal),
                        progress: progress,
                        detail: "\(Int((progress * 100).rounded()))%",
                        urgent: false
                    )
                    .accessibilityIdentifier("path.goal.year")
                }
                if let boss {
                    let record = GameRules.daysHit(boss, in: store.state, through: store.today, calendar: store.calendar)
                    let left = GameRules.daysLeft(boss, today: store.today, calendar: store.calendar)
                    GoalBar(
                        title: ShortName.make(boss.title),
                        progress: record.elapsed == 0 ? 0 : Double(record.hit) / Double(record.elapsed),
                        detail: String(localized: "\(left)d"),
                        urgent: true
                    )
                    .accessibilityValue(String(localized: "\(left) days left"))
                    .accessibilityIdentifier("path.goal.boss")
                }
            }
        }
    }
}

/// "Leave the job ━━━━──── 38%" on one line; stacked at large text sizes.
struct GoalBar: View {
    let title: String
    let progress: Double
    let detail: String
    let urgent: Bool

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize > .xxLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Theme.Spacing.m))
        layout {
            Text(title)
                .font(.subheadline)
                .lineLimit(typeSize > .xxLarge ? nil : 1)
                .frame(width: typeSize > .xxLarge ? nil : 120, alignment: .leading)
            // A thick ink bar on a pale track, like the mock; ProgressView's track is too thin.
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.Colors.well)
                    Capsule().fill(Theme.Colors.accent)
                        .frame(width: proxy.size.width * min(max(progress, 0), 1))
                }
            }
            .frame(height: 7)
            .accessibilityHidden(true)
            Text(detail)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(urgent ? Theme.Colors.deadline : Theme.Colors.accent)
                .frame(minWidth: 40, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(Int((min(max(progress, 0), 1) * 100).rounded())) percent")
    }
}

/// A 0.5pt rule in the separator color.
struct Hairline: View {
    var body: some View {
        Rectangle().fill(Theme.Colors.separator).frame(height: 0.5).accessibilityHidden(true)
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

/// A goal as a short name: whole words up to about 24 characters, no ellipsis
/// ("Leave the job and go full time" becomes "Leave the job and go"; one long word is cut).
enum ShortName {
    static func make(_ text: String, limit: Int = 24) -> String {
        var line = ResetSession.headline(text, maxLength: 200)
        // Prefer the first clause ("Secure a seed check" from "Secure a seed check by June, so…").
        for breaker in [",", ";", ":", " - ", " \u{2014} ", " by ", " so ", " and ", " while ", " that ", " with ", " to become "] {
            if let range = line.range(of: breaker, options: .caseInsensitive) {
                let clause = String(line[..<range.lowerBound])
                if clause.split(separator: " ").count >= 2 {
                    line = clause
                }
            }
        }
        var name = ""
        for word in line.split(separator: " ") {
            let next = name.isEmpty ? String(word) : name + " " + word
            if next.count > limit {
                break
            }
            name = next
        }
        let trimmed = name.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-–—"))
        return trimmed.isEmpty ? String(line.prefix(limit)) : trimmed
    }
}
