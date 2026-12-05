import Charts
import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Old you vs new you: your path's jumps on the line that keeping commitments bends upward,
/// against the autopilot line from your anti-vision. Ink only; the gap between them is what's at stake.
struct TwoPathsSection: View {
    let store: LifeStore
    let mapPath: () -> Void
    @State private var horizon: Trajectory.Horizon = .year

    private var trajectory: Trajectory? {
        Trajectory.make(store.state, at: store.now, horizon: horizon, calendar: store.calendar)
    }

    var body: some View {
        ListHeading("Old you, new you")
        if let trajectory {
            Picker("How far ahead", selection: $horizon) {
                Text("3 months").tag(Trajectory.Horizon.threeMonths)
                Text("1 year").tag(Trajectory.Horizon.year)
                Text("5 years").tag(Trajectory.Horizon.fiveYears)
            }
            .pickerStyle(.segmented)
            .padding(.top, Theme.Spacing.m)
            .accessibilityIdentifier("futures.horizon")

            TwoPathsChart(trajectory: trajectory)
                .frame(height: 260)
                .padding(Theme.Spacing.m)
                .background(Theme.Colors.card, in: .rect(cornerRadius: Theme.Radius.card))
                .padding(.top, Theme.Spacing.m)
                .accessibilityIdentifier("futures.chart")

            PaceRows(trajectory: trajectory, antiVision: store.state.direction.antiVision, now: store.now, calendar: store.calendar)
        } else {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text("Map your path to see two futures: where your jumps lead if you keep your word, and where autopilot leads.")
                    .font(.notes)
                    .foregroundStyle(.secondary)
                Button("Map your path", systemImage: "point.topleft.down.to.point.bottomright.curvepath", action: mapPath)
                    .font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("futures.chart.map")
            }
            .padding(.top, Theme.Spacing.s)
        }
    }
}

struct TwoPathsChart: View {
    let trajectory: Trajectory

    private let ink = Theme.Colors.accent
    private let gray = Theme.Colors.someday

    var body: some View {
        Chart {
            // The gap between the two futures.
            ForEach(Array(zip(trajectory.newYou, trajectory.oldYou).enumerated()), id: \.offset) { item in
                AreaMark(
                    x: .value("Date", item.element.0.date),
                    yStart: .value("Old you", item.element.1.level),
                    yEnd: .value("New you", item.element.0.level)
                )
                .foregroundStyle(ink.opacity(0.07))
            }
            ForEach(trajectory.oldYou, id: \.date) { point in
                LineMark(x: .value("Date", point.date), y: .value("Level", point.level), series: .value("Line", "Old you"))
                    .foregroundStyle(gray)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 4]))
            }
            ForEach(trajectory.past, id: \.date) { point in
                LineMark(x: .value("Date", point.date), y: .value("Level", point.level), series: .value("Line", "Your record"))
                    .foregroundStyle(ink)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            ForEach(trajectory.newYou, id: \.date) { point in
                LineMark(x: .value("Date", point.date), y: .value("Level", point.level), series: .value("Line", "New you"))
                    .foregroundStyle(ink)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 6]))
            }
            RuleMark(x: .value("Today", trajectory.today))
                .foregroundStyle(ink.opacity(0.3))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .annotation(position: .top, alignment: .leading, spacing: 2) {
                    Text("Today").font(.caption2.weight(.semibold)).foregroundStyle(ink)
                }
            if let end = trajectory.oldYou.last {
                PointMark(x: .value("Date", end.date), y: .value("Level", end.level))
                    .symbol {
                        Circle().strokeBorder(gray, lineWidth: 1.5).background(Circle().fill(Theme.Colors.card)).frame(width: 9, height: 9)
                    }
                    .annotation(
                        position: .bottom,
                        alignment: .trailing,
                        spacing: 4,
                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                    ) {
                        Text("Autopilot").font(.caption).foregroundStyle(gray)
                    }
            }
            ForEach(trajectory.milestones) { milestone in
                PointMark(x: .value("Date", milestone.date), y: .value("Level", milestone.level))
                    .symbol {
                        Checkbox(milestone.isDone ? .done : .open)
                            .background(Theme.Colors.card, in: .rect(cornerRadius: Theme.Radius.checkbox))
                    }
                    .annotation(
                        position: milestone.isDestination ? .leading : milestone.isDone ? .bottomTrailing : .topLeading,
                        alignment: .center,
                        spacing: 4,
                        overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
                    ) {
                        Text(milestone.title)
                            .font(.caption.weight(milestone.isDestination ? .bold : .medium))
                            .foregroundStyle(ink)
                            .lineLimit(2)
                            .frame(maxWidth: 130, alignment: milestone.isDestination ? .trailing : .leading)
                            .padding(.horizontal, 2)
                            .background(Theme.Colors.card.opacity(0.85), in: .rect(cornerRadius: 3))
                    }
            }
        }
        .chartXScale(domain: trajectory.start ... trajectory.end)
        .chartYScale(domain: 0 ... Double(trajectory.jumpCount) + 0.5)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(Theme.Colors.checkboxStroke.opacity(0.5))
                AxisValueLabel(format: .dateTime.month(.abbreviated).year(.twoDigits))
                    .foregroundStyle(gray)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Old you, new you chart"))
        .accessibilityValue(Text(summary))
    }

    /// What the chart says, for VoiceOver.
    private var summary: String {
        let done = trajectory.milestones.filter(\.isDone).map(\.title)
        let ahead = trajectory.projected.map { "\($0.title), \($0.date.formatted(.dateTime.month(.wide).year()))" }
        var parts: [String] = []
        if !done.isEmpty {
            parts.append(String(localized: "Done: \(done.joined(separator: ", "))."))
        }
        if !ahead.isEmpty {
            parts.append(String(localized: "At your pace: \(ahead.joined(separator: "; "))."))
        }
        parts.append(String(localized: "On autopilot, you stay about where you are."))
        return parts.joined(separator: " ")
    }
}

/// What the lines mean, in words: your pace, rough dates for each jump, and the future you refuse.
struct PaceRows: View {
    let trajectory: Trajectory
    let antiVision: String
    let now: Date
    let calendar: Calendar

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Group {
                if trajectory.keepRate != nil {
                    Text("At your pace: kept \(trajectory.kept) of \(trajectory.asked) in the last two weeks")
                } else {
                    Text("At an even pace, until you've answered a few check-ins")
                }
            }
            .font(.meta.weight(.semibold))

            row(title: "New you", detail: landings) {
                Circle().fill(Theme.Colors.accent)
            }
            row(title: "Old you", detail: autopilot) {
                Circle().strokeBorder(Theme.Colors.someday, style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
            }
            Text("An estimate from your pace, not a promise. Keep more, and every jump moves closer.")
                .font(.meta)
                .foregroundStyle(.secondary)
        }
        .padding(.top, Theme.Spacing.l)
    }

    private var landings: String {
        if trajectory.projected.isEmpty {
            return String(localized: "Every jump made. Map the next path.")
        }
        return trajectory.projected.map { landing in
            let sameYear = calendar.component(.year, from: landing.date) == calendar.component(.year, from: now)
            let date = sameYear
                ? landing.date.formatted(.dateTime.month(.abbreviated))
                : landing.date.formatted(.dateTime.month(.abbreviated).year())
            return String(localized: "\(landing.title) by \(date)")
        }
        .joined(separator: " · ")
    }

    private var autopilot: String {
        let quote = ResetSession.headline(antiVision, maxLength: 90)
        return quote.isEmpty ? String(localized: "Where autopilot was already taking you.") : "“\(quote)”"
    }

    private func row(title: LocalizedStringKey, detail: String, @ViewBuilder marker: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            marker()
                .frame(width: 12, height: 12)
                .alignmentGuide(.firstTextBaseline) { $0.height * 0.85 }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body)
                Text(detail).font(.meta).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Old you, new you") {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            TwoPathsSection(store: .preview(), mapPath: {})
        }
        .padding(.horizontal, Theme.Spacing.xl)
    }
    .background(Theme.Colors.ground)
}

#Preview("No path yet") {
    let state: LifeState = {
        var state = Samples.activeState(now: .now)
        state.path = nil
        return state
    }()
    VStack(alignment: .leading, spacing: 0) {
        TwoPathsSection(store: .seeded(state), mapPath: {})
    }
    .padding(.horizontal, Theme.Spacing.xl)
    .background(Theme.Colors.ground)
}

#Preview("Dark, large text") {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            TwoPathsSection(store: .preview(), mapPath: {})
        }
        .padding(.horizontal, Theme.Spacing.xl)
    }
    .background(Theme.Colors.ground)
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility2)
}
