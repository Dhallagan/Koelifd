import Charts
import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Old you vs new you: your path's jumps on the line that keeping commitments bends upward,
/// against the autopilot line from your anti-vision. Ink only; the gap between them is what's at stake.
struct TwoPathsSection: View {
    let store: LifeStore
    /// Opens the path editor, from the sketch shown before a path is mapped.
    var mapPath: () -> Void = {}
    @State private var horizon: Trajectory.Horizon = .year

    private var trajectory: Trajectory? {
        Trajectory.make(store.state, at: store.now, horizon: horizon, calendar: store.calendar)
    }

    var body: some View {
        // Without a path: a sketch of the two lines with the one "Map my path" button on it.
        if trajectory == nil {
            UnmappedSketch(destination: sketchDestination, mapPath: mapPath)
                .frame(height: 170)
                .padding(.top, Theme.Spacing.m)
        }
        if let trajectory {
            // Pills, not a segmented control: quieter, like the mock.
            HStack(spacing: Theme.Spacing.s) {
                ForEach([Trajectory.Horizon.year, .fiveYears]) { option in
                    Button { horizon = option } label: {
                        Text(label(option))
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, Theme.Spacing.m)
                            .padding(.vertical, 6)
                            .foregroundStyle(option == horizon ? Theme.Colors.onSelection : Theme.Colors.accent)
                            .background(option == horizon ? Theme.Colors.selection : Theme.Colors.well, in: .capsule)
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
                .frame(height: 170)
                .padding(.top, Theme.Spacing.s)
                .accessibilityIdentifier("futures.chart")
        }
    }

    private var sketchDestination: String {
        let vision = store.state.direction.yearGoal.isEmpty ? store.state.direction.vision : store.state.direction.yearGoal
        return vision.isEmpty ? String(localized: "New you") : ShortName.make(vision)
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
                    Text("TODAY").font(.caption2).tracking(0.6).foregroundStyle(gray)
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
                        // Small open squares, filled once done; the destination is the solid one.
                        RoundedRectangle(cornerRadius: 2)
                            .fill(milestone.isDone || milestone.isDestination ? ink : Theme.Colors.ground)
                            .strokeBorder(ink, lineWidth: 1.5)
                            .frame(width: milestone.isDestination ? 11 : 9, height: milestone.isDestination ? 11 : 9)
                    }
                    .annotation(
                        position: labelPosition(milestone),
                        alignment: .center,
                        spacing: 4,
                        overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
                    ) {
                        // Only the destination and the next two jumps get words, so the map stays calm.
                        if labelled.contains(milestone.id) {
                            Text(ResetSession.headline(milestone.title, maxLength: 22))
                                .font(.caption2.weight(milestone.isDestination ? .bold : .regular))
                                .foregroundStyle(ink)
                                .lineLimit(1)
                        }
                    }
            }
        }
        .chartXScale(domain: trajectory.start ... trajectory.end)
        // Headroom above the destination for its label.
        .chartYScale(domain: 0 ... Double(trajectory.jumpCount) + 1)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartXAxis(.hidden)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Old you, new you chart"))
        .accessibilityValue(Text(summary))
    }

    private var labelled: Set<UUID> {
        let ahead = trajectory.milestones.filter { !$0.isDone && !$0.isDestination }.prefix(2)
        return Set(ahead.map(\.id) + trajectory.milestones.filter(\.isDestination).map(\.id))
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
        // Rough label width as a share of a phone-width plot (about 5.5pt a character, 22 at most).
        let width = min(22, Double(milestone.title.count)) * 5.5 / 320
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

/// Before a path is mapped: the same two lines, drawn loosely. The dotted new line rises to where you
/// want to be, the dashed autopilot line sinks, and the button in the gap maps the jumps between.
struct UnmappedSketch: View {
    let destination: String
    let mapPath: () -> Void

    private let ink = Theme.Colors.accent
    private let gray = Theme.Colors.someday

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let today = CGPoint(x: width * 0.22, y: height * 0.62)
            let goal = CGPoint(x: width - 6, y: height * 0.16)
            let autopilot = CGPoint(x: width - 6, y: height * 0.86)
            ZStack(alignment: .topLeading) {
                Path { path in
                    path.move(to: today)
                    path.addLine(to: goal)
                    path.addLine(to: autopilot)
                    path.closeSubpath()
                }
                .fill(ink.opacity(0.06))
                Path { path in
                    path.move(to: CGPoint(x: today.x, y: 0))
                    path.addLine(to: CGPoint(x: today.x, y: height))
                }
                .stroke(Theme.Colors.checkboxStroke.opacity(0.6), lineWidth: 1)
                Path { path in
                    path.move(to: CGPoint(x: 0, y: today.y))
                    path.addLine(to: today)
                }
                .stroke(ink, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                Path { path in
                    path.move(to: today)
                    path.addLine(to: autopilot)
                }
                .stroke(gray, style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
                Path { path in
                    path.move(to: today)
                    path.addLine(to: goal)
                }
                .stroke(ink, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 6]))
                Circle().fill(ink).frame(width: 10, height: 10).position(today)
                RoundedRectangle(cornerRadius: 2).fill(ink).frame(width: 11, height: 11).position(goal)
                Circle().strokeBorder(gray, lineWidth: 1.5).background(Circle().fill(Theme.Colors.ground))
                    .frame(width: 9, height: 9).position(autopilot)
                Text("TODAY").font(.caption2).tracking(0.6).foregroundStyle(gray)
                    .position(x: today.x + 22, y: 8)
                Text(destination).font(.caption.weight(.bold)).foregroundStyle(ink).lineLimit(1)
                    .frame(width: width * 0.6, alignment: .trailing)
                    .position(x: width - 6 - width * 0.3, y: goal.y - 14)
                Text("Autopilot").font(.caption2).foregroundStyle(gray)
                    .frame(width: 120, alignment: .trailing)
                    .position(x: width - 66, y: autopilot.y - 14)
                Button(action: mapPath) {
                    Label("Map my path", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, Theme.Spacing.l)
                        .frame(minHeight: 44)
                        .foregroundStyle(Theme.Colors.onSelection)
                        .background(Theme.Colors.selection, in: .capsule)
                }
                .buttonStyle(.plain)
                .position(x: width * 0.6, y: height * 0.52)
                .accessibilityIdentifier("path.map")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Your two futures, not mapped yet")
    }
}
