import SwiftUI

/// What Koe is doing right now. Each one has its own small animation, so the coach
/// says what it is doing instead of showing typing dots or sparkles.
public enum KoeActivity: Sendable, Equatable {
    /// Reading what you just said.
    case reading
    /// Turning it into commitments.
    case planning
    /// Drafting a plan or a path.
    case writing
    /// Checking what's due.
    case checking
    /// Quiet until the next check-in.
    case waiting(until: Date)
    /// Hearing a brain dump.
    case listening

    public var label: String {
        switch self {
        case .reading: String(localized: "Reading")
        case .planning: String(localized: "Planning")
        case .writing: String(localized: "Writing")
        case .checking: String(localized: "Checking")
        case .waiting: String(localized: "Waiting")
        case .listening: String(localized: "Listening")
        }
    }

    /// The longer line beside the tile.
    public var caption: String {
        switch self {
        case .reading: String(localized: "Reading what you said")
        case .planning: String(localized: "Turning it into to-dos")
        case .writing: String(localized: "Writing a first draft")
        case .checking: String(localized: "Checking what's due")
        case let .waiting(date):
            String(localized: "Back at \(date.formatted(date: .omitted, time: .shortened))")
        case .listening: String(localized: "Say it all. Koe sorts it.")
        }
    }
}

/// A dark squircle with a bespoke micro-animation and a quiet label.
/// Honors Reduce Motion by holding a representative still frame.
public struct StatusTile: View {
    private let activity: KoeActivity
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 64
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ activity: KoeActivity, size: CGFloat? = nil) {
        self.activity = activity
        if let size {
            _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        }
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let time = reduceMotion ? 0.6 : context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, canvasSize in
                Glyph.draw(activity, at: time, in: &canvas, size: canvasSize)
            }
        }
        .padding(size * 0.16)
        .frame(width: size, height: size)
        .background(Theme.Colors.tile, in: .rect(cornerRadius: size * 0.3, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
        .accessibilityElement()
        .accessibilityLabel(Text("Koe: \(activity.caption)"))
    }
}

/// A tile with its caption, for the coach thread.
public struct StatusRow: View {
    private let activity: KoeActivity

    public init(_ activity: KoeActivity) {
        self.activity = activity
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            StatusTile(activity, size: 44)
            VStack(alignment: .leading, spacing: 1) {
                Text(activity.label).font(.subheadline.weight(.semibold))
                Text(activity.caption).font(.meta).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Koe: \(activity.caption)"))
        .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .leading)))
    }
}

/// The drawings. All geometry is in unit space and scaled to the canvas.
enum Glyph {
    static func draw(_ activity: KoeActivity, at time: TimeInterval, in canvas: inout GraphicsContext, size: CGSize) {
        let unit = min(size.width, size.height)
        switch activity {
        case .reading: reading(time, &canvas, unit)
        case .planning: planning(time, &canvas, unit)
        case .writing: writing(time, &canvas, unit)
        case .checking: checking(time, &canvas, unit)
        case .waiting: waiting(time, &canvas, unit)
        case .listening: listening(time, &canvas, unit)
        }
    }

    private static let ink = GraphicsContext.Shading.color(Theme.Colors.tileInk)
    private static let dim = GraphicsContext.Shading.color(Theme.Colors.tileDim)

    private static func phase(_ time: TimeInterval, period: Double) -> Double {
        time.truncatingRemainder(dividingBy: period) / period
    }

    private static func capsule(_ rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: rect.height / 2, style: .continuous)
    }

    /// Three lines of text with a bright segment sweeping across each in turn.
    private static func reading(_ time: TimeInterval, _ canvas: inout GraphicsContext, _ unit: CGFloat) {
        let lines: [CGFloat] = [1, 0.78, 0.9]
        let height = unit * 0.1
        let progress = phase(time, period: 2.4) * Double(lines.count)
        for (index, width) in lines.enumerated() {
            let y = unit * (0.24 + CGFloat(index) * 0.24)
            let full = CGRect(x: 0, y: y, width: unit * width, height: height)
            canvas.fill(capsule(full), with: dim)
            let local = min(max(progress - Double(index), 0), 1)
            if local > 0 {
                canvas.fill(capsule(CGRect(x: 0, y: y, width: max(height, full.width * local), height: height)), with: ink)
            }
        }
    }

    /// A short list whose boxes tick one by one, then reset.
    private static func planning(_ time: TimeInterval, _ canvas: inout GraphicsContext, _ unit: CGFloat) {
        let ticked = Int(phase(time, period: 3) * 4)
        for index in 0 ..< 3 {
            let y = unit * (0.12 + CGFloat(index) * 0.3)
            let box = CGRect(x: 0, y: y, width: unit * 0.2, height: unit * 0.2)
            let done = index < ticked
            let shape = Path(roundedRect: box, cornerRadius: unit * 0.05, style: .continuous)
            if done {
                canvas.fill(shape, with: ink)
            } else {
                canvas.stroke(shape, with: ink, lineWidth: unit * 0.035)
            }
            let bar = CGRect(x: unit * 0.3, y: y + unit * 0.06, width: unit * (index == 1 ? 0.5 : 0.68), height: unit * 0.08)
            canvas.fill(capsule(bar), with: done ? dim : ink)
        }
    }

    /// A caret that types a growing line, then a new line.
    private static func writing(_ time: TimeInterval, _ canvas: inout GraphicsContext, _ unit: CGFloat) {
        let progress = phase(time, period: 2.8)
        let firstLine = min(progress * 2, 1)
        let secondLine = max(progress * 2 - 1, 0)
        let height = unit * 0.1
        canvas.fill(capsule(CGRect(x: 0, y: unit * 0.3, width: max(height, unit * 0.82 * firstLine), height: height)), with: dim)
        if secondLine > 0 {
            canvas.fill(capsule(CGRect(x: 0, y: unit * 0.56, width: max(height, unit * 0.55 * secondLine), height: height)), with: dim)
        }
        let caretX = secondLine > 0 ? unit * 0.55 * secondLine : unit * 0.82 * firstLine
        let caretY = secondLine > 0 ? unit * 0.5 : unit * 0.24
        let blink = phase(time, period: 0.8) < 0.6
        if blink {
            canvas.fill(capsule(CGRect(x: caretX + unit * 0.04, y: caretY, width: unit * 0.05, height: unit * 0.22)), with: ink)
        }
    }

    /// A ring that draws itself, then a check.
    private static func checking(_ time: TimeInterval, _ canvas: inout GraphicsContext, _ unit: CGFloat) {
        let progress = phase(time, period: 2.2)
        let ring = min(progress / 0.6, 1)
        let tick = min(max((progress - 0.6) / 0.25, 0), 1)
        let center = CGPoint(x: unit / 2, y: unit / 2)
        var circle = Path()
        circle.addArc(center: center, radius: unit * 0.4, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * ring), clockwise: false)
        canvas.stroke(circle, with: ink, style: StrokeStyle(lineWidth: unit * 0.08, lineCap: .round))
        if tick > 0 {
            var check = Path()
            check.move(to: CGPoint(x: unit * 0.3, y: unit * 0.52))
            check.addLine(to: CGPoint(x: unit * 0.45, y: unit * 0.66))
            check.addLine(to: CGPoint(x: unit * 0.71, y: unit * 0.38))
            canvas.stroke(
                check.trimmedPath(from: 0, to: tick),
                with: ink,
                style: StrokeStyle(lineWidth: unit * 0.08, lineCap: .round, lineJoin: .round)
            )
        }
    }

    /// Five bars breathing like a voice, the middle one tallest.
    private static func listening(_ time: TimeInterval, _ canvas: inout GraphicsContext, _ unit: CGFloat) {
        let base: [Double] = [0.35, 0.6, 1, 0.6, 0.35]
        let width = unit * 0.1
        for (index, scale) in base.enumerated() {
            let wave = 0.55 + 0.45 * sin(time * 5.2 + Double(index) * 1.3) * sin(time * 2.1 + Double(index))
            let height = unit * 0.9 * scale * wave + width
            let x = unit * (0.1 + CGFloat(index) * 0.2) - width / 2
            canvas.fill(capsule(CGRect(x: x, y: (unit - height) / 2, width: width, height: height)), with: ink)
        }
    }

    /// A bead dropping slowly down a dotted line into a ring: time passing until the check-in.
    private static func waiting(_ time: TimeInterval, _ canvas: inout GraphicsContext, _ unit: CGFloat) {
        let progress = phase(time, period: 3.2)
        let x = unit / 2
        for index in 0 ..< 5 {
            let y = unit * (0.04 + CGFloat(index) * 0.09)
            canvas.fill(Path(ellipseIn: CGRect(x: x - unit * 0.035, y: y, width: unit * 0.07, height: unit * 0.07)), with: dim)
        }
        let ringCenter = CGPoint(x: x, y: unit * 0.7)
        canvas.stroke(
            Path(ellipseIn: CGRect(x: ringCenter.x - unit * 0.22, y: ringCenter.y - unit * 0.22, width: unit * 0.44, height: unit * 0.44)),
            with: ink, lineWidth: unit * 0.07
        )
        let eased = 0.5 - cos(progress * .pi) / 2
        let beadY = unit * 0.04 + (ringCenter.y - unit * 0.04) * eased
        let bead = unit * 0.13
        canvas.fill(Path(ellipseIn: CGRect(x: x - bead / 2, y: beadY - bead / 2, width: bead, height: bead)), with: ink)
    }
}

#Preview("Koe's tiles") {
    VStack(spacing: 24) {
        HStack(spacing: 24) {
            StatusTile(.reading)
            StatusTile(.planning)
            StatusTile(.writing)
        }
        HStack(spacing: 24) {
            StatusTile(.checking)
            StatusTile(.waiting(until: .now.addingTimeInterval(3600)))
            StatusTile(.listening)
        }
        StatusRow(.waiting(until: .now.addingTimeInterval(3600)))
    }
    .padding()
    .background(Theme.Colors.ground)
}

/// A row of small dots with the current one in ink: where you are in a sequence.
public struct DotPager: View {
    private let index: Int
    private let count: Int

    public init(index: Int, count: Int) {
        self.index = index
        self.count = count
    }

    public var body: some View {
        HStack(spacing: 5) {
            ForEach(0 ..< count, id: \.self) { dot in
                Capsule()
                    .fill(dot == index ? Theme.Colors.accent : dot < index ? Theme.Colors.someday : Theme.Colors.checkboxStroke)
                    .frame(width: dot == index ? 14 : 5, height: 5)
            }
        }
        .animation(.snappy, value: index)
        .accessibilityElement()
        .accessibilityLabel(Text("Question \(index + 1) of \(count)"))
    }
}
