import Charts
import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Old you vs new you: your path's jumps on the line that keeping commitments bends upward,
/// against the autopilot line from your anti-vision. Ink only; the gap between them is what's at stake.
struct TwoPathsSection: View {
    let store: LifeStore
    @State private var horizon: Trajectory.Horizon = .year

    private var trajectory: Trajectory? {
        Trajectory.make(store.state, at: store.now, horizon: horizon, calendar: store.calendar)
    }

    var body: some View {
        // Without a path there is no chart; Your Path below has the one "Map my path" button.
        if let trajectory {
            // Pills, not a segmented control: quieter, like the mock.
            HStack(spacing: Theme.Spacing.s) {
                ForEach(Trajectory.Horizon.allCases) { option in
                    Button { horizon = option } label: {
                        Text(label(option))
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, Theme.Spacing.m)
                            .padding(.vertical, 6)
                            .foregroundStyle(option == horizon ? Theme.Colors.onAccent : Theme.Colors.accent)
                            .background(option == horizon ? Theme.Colors.accent : Theme.Colors.well, in: .capsule)
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(option == horizon ? .isSelected : [])
                }
            }
            .padding(.top, Theme.Spacing.s)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("How far ahead")
            .accessibilityIdentifier("futures.horizon")

            TwoPathsChart(trajectory: trajectory)
                // The chart has a fixed height, so its labels stop growing at xxLarge. VoiceOver reads its summary.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .frame(height: 240)
                .padding(.top, Theme.Spacing.s)
                .accessibilityIdentifier("futures.chart")
        }
    }

    private func label(_ horizon: Trajectory.Horizon) -> LocalizedStringKey {
        switch horizon {
        case .threeMonths: "3 months"
        case .year: "1 year"
        case .fiveYears: "5 years"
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
                        Circle()
                            .strokeBorder(gray, lineWidth: 1.5)
                            .background(Circle().fill(Theme.Colors.ground))
                            .frame(width: 9, height: 9)
                    }
                    .annotation(
                        position: .top,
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
                            .background(Theme.Colors.ground, in: .rect(cornerRadius: Theme.Radius.checkbox))
                    }
                    .annotation(
                        position: labelPosition(milestone),
                        alignment: .center,
                        spacing: 6,
                        overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
                    ) {
                        Text(milestone.title)
                            .font(.caption.weight(milestone.isDestination ? .bold : .medium))
                            .foregroundStyle(ink)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 2)
                            .background(Theme.Colors.ground.opacity(0.85), in: .rect(cornerRadius: 3))
                            .frame(maxWidth: 170, alignment: labelPosition(milestone) == .top ? .center : .leading)
                    }
            }
        }
        .chartXScale(domain: trajectory.start ... trajectory.end)
        // Headroom above the destination for its label.
        .chartYScale(domain: 0 ... Double(trajectory.jumpCount) + 1)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(Theme.Colors.checkboxStroke.opacity(0.5))
                AxisValueLabel {
                    // A label on the chart's right edge gets cut off: skip it.
                    if let date = value.as(Date.self), date < labelCutoff {
                        Text(axisLabel(date)).foregroundStyle(gray)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Old you, new you chart"))
        .accessibilityValue(Text(summary))
    }

    private var spansYears: Bool {
        trajectory.end.timeIntervalSince(trajectory.start) > 2 * 365 * 86400
    }

    private var labelCutoff: Date {
        trajectory.end.addingTimeInterval(-trajectory.end.timeIntervalSince(trajectory.start) * 0.1)
    }

    /// "Oct ’27", or "2027" over years. "Oct 27" would read as a day, and "Oct 2027" doesn't fit four across.
    private func axisLabel(_ date: Date) -> String {
        if spansYears {
            return date.formatted(.dateTime.year())
        }
        return "\(date.formatted(.dateTime.month(.abbreviated))) ’\(date.formatted(.dateTime.year(.twoDigits)))"
    }

    /// Done jumps label below-right. Open jumps label to the right, level with the box, in the empty space under
    /// the rising line, unless the box is past the middle and the label won't fit; then above it, like the destination.
    private func labelPosition(_ milestone: Trajectory.Milestone) -> AnnotationPosition {
        if milestone.isDone {
            return .bottomTrailing
        }
        if milestone.isDestination {
            return .top
        }
        let span = trajectory.end.timeIntervalSince(trajectory.start)
        let fraction = span > 0 ? milestone.date.timeIntervalSince(trajectory.start) / span : 0
        // Rough label width as a share of a phone-width plot (about 6.5pt a character, 2 lines of 170pt).
        let width = min(170, Double(milestone.title.count) * 6.5) / 320
        return fraction + width > 0.95 ? .top : .trailing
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
        parts.append(String(localized: "On autopilot, you slowly slide back from where you are today."))
        return parts.joined(separator: " ")
    }
}

#Preview("Old you, new you") {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            TwoPathsSection(store: .preview())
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
        TwoPathsSection(store: .seeded(state))
    }
    .padding(.horizontal, Theme.Spacing.xl)
    .background(Theme.Colors.ground)
}

#Preview("Dark, large text") {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            TwoPathsSection(store: .preview())
        }
        .padding(.horizontal, Theme.Spacing.xl)
    }
    .background(Theme.Colors.ground)
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility2)
}
