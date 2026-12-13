import SwiftUI
import UIKit

/// Koelife design tokens: Things 3 structure on stone paper and ink. See docs/design/design-system.md.
/// Stone ground, ink for "yours to do", checkboxes for commitments, pies for progress,
/// ink headings with a hairline, notes in gray, dark squircle tiles for what Koe is doing.
public enum Theme {
    public enum Colors {
        /// Stone paper: a warm gray, never cream.
        public static let ground = adaptive(light: 0xECEAE6, dark: 0x0E0E0F)
        public static let card = adaptive(light: 0xFBFAF8, dark: 0x1C1C1E)
        public static let well = adaptive(light: 0xE2DFDA, dark: 0x242426)

        /// The one accent is ink: checkboxes, headings, Magic Plus, progress pies, links.
        public static let accent = adaptive(light: 0x1B1B1D, dark: 0xF2F0EC)
        public static let onAccent = adaptive(light: 0xFBFAF8, dark: 0x1B1B1D)
        /// Filled controls (selected tab, Done chip, selected day, mic). Ink on paper in light mode; in dark
        /// mode a raised gray, because full-white fills are the loudest thing on a black screen.
        public static let selection = adaptive(light: 0x1B1B1D, dark: 0x48484C)
        public static let onSelection = adaptive(light: 0xFBFAF8, dark: 0xF2F0EC)
        /// "Today" star and the vision: ink too, so color only ever means a deadline.
        public static let star = adaptive(light: 0x1B1B1D, dark: 0xF2F0EC)
        /// Deadlines and due-today flags (never used for failure). The only color in the app.
        public static let deadline = adaptive(light: 0xD8433B, dark: 0xFF6A5F)
        /// Logbook / kept history.
        public static let logbook = adaptive(light: 0x1B1B1D, dark: 0xF2F0EC)
        /// Moved to tomorrow, someday.
        public static let someday = adaptive(light: 0x76716A, dark: 0xA19C95)
        /// Evening / anti-vision moon.
        public static let evening = adaptive(light: 0x76716A, dark: 0xA19C95)

        /// Koe's status tiles: always dark, in both appearances.
        public static let tile = adaptive(light: 0x1C1C1E, dark: 0x2A2A2D)
        public static let tileInk = Color.white
        public static let tileDim = Color.white.opacity(0.32)
        public static let tileLabel = Color.white.opacity(0.55)

        public static let checkboxStroke = adaptive(light: 0xB9B5AE, dark: 0x5A5A5E)
        public static let separator = Color(uiColor: .separator)

        public static let userBubble = adaptive(light: 0x1B1B1D, dark: 0x48484C)
        public static let onUserBubble = adaptive(light: 0xFBFAF8, dark: 0xF2F0EC)
        public static let coachBubble = adaptive(light: 0xFBFAF8, dark: 0x1C1C1E)

        static func adaptive(light: UInt32, dark: UInt32) -> Color {
            Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
        }
    }

    public enum Spacing {
        public static let xs: CGFloat = 4
        public static let s: CGFloat = 8
        public static let m: CGFloat = 12
        public static let l: CGFloat = 16
        public static let xl: CGFloat = 24
        public static let xxl: CGFloat = 32
    }

    public enum Radius {
        public static let checkbox: CGFloat = 5
        public static let bubble: CGFloat = 18
        public static let card: CGFloat = 12
        public static let tag: CGFloat = 6
        /// Koe's status tile (continuous squircle).
        public static let tile: CGFloat = 22
    }
}

public extension Font {
    /// Screen title next to its colored icon ("★ Today").
    static let listTitle = Self.system(.title, weight: .bold)
    /// A to-do / commitment row.
    static let row = Self.body
    /// Notes under a title, the user's own words.
    static let notes = Self.callout
    /// Heading inside a list (blue, with a hairline).
    static let heading = Self.subheadline.weight(.semibold)
    /// Metadata: when, tags, counts.
    static let meta = Self.footnote
    /// Big questions in the reset.
    static let question = Self.title2.bold()
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

// MARK: Components

/// The state of a commitment's box.
public enum CheckState: Sendable, Equatable {
    case open, done, cancelled
}

/// Things-style checkbox: a small rounded square. Ink fill + check when done, × when dropped.
public struct Checkbox: View {
    private let state: CheckState
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 20

    public init(_ state: CheckState) {
        self.state = state
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.checkbox, style: .continuous)
        ZStack {
            switch state {
            case .open:
                // Heavy ink border, like Things: the box is the most important thing on the row.
                shape.strokeBorder(Theme.Colors.accent, lineWidth: 2)
            case .done:
                shape.fill(Theme.Colors.accent)
                Image(systemName: "checkmark").font(.system(size: size * 0.55, weight: .bold)).foregroundStyle(Theme.Colors.onAccent)
            case .cancelled:
                shape.strokeBorder(Theme.Colors.checkboxStroke, lineWidth: 1.5)
                Image(systemName: "xmark").font(.system(size: size * 0.5, weight: .bold)).foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        // Sit on a text baseline like a glyph, so the box lines up with the first line beside it.
        .alignmentGuide(.firstTextBaseline) { $0.height * 0.8 }
        .alignmentGuide(.lastTextBaseline) { $0.height * 0.8 }
        .accessibilityHidden(true)
    }
}

/// Things-style project progress: an outlined circle that fills like a pie.
public struct ProgressPie: View {
    private let progress: Double
    private let color: Color
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 18

    public init(_ progress: Double, color: Color = Theme.Colors.accent, size: CGFloat? = nil) {
        self.progress = min(max(progress, 0), 1)
        self.color = color
        if let size {
            _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        }
    }

    public var body: some View {
        ZStack {
            Circle().strokeBorder(color, lineWidth: max(1.5, size / 12))
            Pie(progress: progress).fill(color).padding(max(3, size / 6))
        }
        .frame(width: size, height: size)
        .animation(.smooth, value: progress)
        .accessibilityHidden(true)
    }

    private struct Pie: Shape {
        var progress: Double
        var animatableData: Double {
            get { progress }
            set { progress = newValue }
        }

        func path(in rect: CGRect) -> Path {
            var path = Path()
            guard progress > 0 else { return path }
            let center = CGPoint(x: rect.midX, y: rect.midY)
            path.move(to: center)
            path.addArc(
                center: center,
                radius: rect.width / 2,
                startAngle: .degrees(-90),
                endAngle: .degrees(-90 + 360 * progress),
                clockwise: false
            )
            path.closeSubpath()
            return path
        }
    }
}

/// A big list title with its colored icon: "★ Today".
public struct ListTitle: View {
    private let title: LocalizedStringKey
    private let symbol: String
    private let color: Color

    public init(_ title: LocalizedStringKey, symbol: String, color: Color) {
        self.title = title
        self.symbol = symbol
        self.color = color
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: symbol).foregroundStyle(color).font(.title2.weight(.semibold)).accessibilityHidden(true)
            Text(title).font(.listTitle)
        }
        .accessibilityAddTraits(.isHeader)
    }
}

/// A heading inside a list: ink text with a hairline beneath, like Things headings.
public struct ListHeading<Trailing: View>: View {
    private let title: LocalizedStringKey
    private let trailing: Trailing

    public init(_ title: LocalizedStringKey, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.heading).foregroundStyle(Theme.Colors.accent)
                Spacer()
                trailing
            }
            Rectangle().fill(Theme.Colors.separator).frame(height: 0.5)
        }
        .padding(.top, Theme.Spacing.xl)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A commitment as a to-do row: checkbox, title, and gray meta underneath.
public struct TodoRow<Meta: View>: View {
    private let title: String
    private let state: CheckState
    private let meta: Meta
    private let toggle: (() -> Void)?

    /// `meta` has no default so an unlabeled trailing closure always binds to it, never to `toggle`.
    public init(_ title: String, state: CheckState, toggle: (() -> Void)? = nil, @ViewBuilder meta: () -> Meta) {
        self.title = title
        self.state = state
        self.toggle = toggle
        self.meta = meta()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.xs) {
            Button { toggle?() } label: {
                // 44pt is the minimum hit area (HIG and the UI test accessibility audit).
                Checkbox(state).frame(width: 44, height: 44, alignment: .leading).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(toggle == nil)
            .padding(.top, -6)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.row)
                    .foregroundStyle(state == .open ? .primary : .secondary)
                    .strikethrough(state == .cancelled)
                meta
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(state == .done ? "Done" : state == .cancelled ? "Dropped" : "Open")
        .accessibilityAction(named: "Mark done") { toggle?() }
    }
}

public extension TodoRow where Meta == EmptyView {
    init(_ title: String, state: CheckState, toggle: (() -> Void)? = nil) {
        self.init(title, state: state, toggle: toggle) { EmptyView() }
    }
}

/// Small gray tag capsule ("Every day", "9:00 AM").
public struct Tag: View {
    private let text: String
    private let symbol: String?
    private let color: Color

    public init(_ text: String, symbol: String? = nil, color: Color = .secondary) {
        self.text = text
        self.symbol = symbol
        self.color = color
    }

    public var body: some View {
        HStack(spacing: 3) {
            if let symbol {
                Image(systemName: symbol).imageScale(.small)
            }
            Text(text)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(color)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Theme.Colors.well, in: .rect(cornerRadius: Theme.Radius.tag, style: .continuous))
    }
}

/// The floating ink "+" in the bottom trailing corner (Magic Plus).
public struct MagicPlus: View {
    private let label: LocalizedStringKey
    private let action: () -> Void

    public init(_ label: LocalizedStringKey = "Add", action: @escaping () -> Void) {
        self.label = label
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: "plus").font(.title2.weight(.semibold)).frame(width: 56, height: 56)
        }
        .inkButton()
        .buttonBorderShape(.circle)
        .accessibilityLabel(Text(label))
    }
}

/// An open to-do, Things style: a raised white card with a subtle shadow.
public struct OpenCard<Content: View>: View {
    private let content: Content
    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) { content }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Colors.card, in: .rect(cornerRadius: Theme.Radius.card, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 10, y: 3)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).strokeBorder(
                    Theme.Colors.separator.opacity(0.5),
                    lineWidth: 0.5
                )
            }
    }
}

/// Non-blocking error banner with an action.
public struct InlineBanner: View {
    private let message: String
    private let actionTitle: LocalizedStringKey
    private let action: () -> Void

    public init(_ message: String, actionTitle: LocalizedStringKey = "Retry", action: @escaping () -> Void) {
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            Image(systemName: "exclamationmark.circle").foregroundStyle(Theme.Colors.deadline).accessibilityHidden(true)
            Text(message).font(.subheadline)
            Spacer(minLength: 0)
            Button(actionTitle, action: action).font(.subheadline.weight(.semibold))
        }
        .padding(Theme.Spacing.m)
        .background(Theme.Colors.well, in: .rect(cornerRadius: Theme.Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

public extension View {
    /// The one filled button: ink glass with paper text. The system's white label would vanish on
    /// the light ink of dark mode, so the label takes `onAccent`.
    func inkButton() -> some View {
        buttonStyle(.glassProminent)
            .tint(Theme.Colors.selection)
            .foregroundStyle(Theme.Colors.onSelection)
    }
}

public extension View {
    /// Paints the status bar area so content scrolling up under a hidden navigation bar
    /// doesn't run into the clock.
    func statusBarBackground(_ color: Color) -> some View {
        overlay(alignment: .top) {
            Color.clear
                .frame(height: 0)
                .background(color, ignoresSafeAreaEdges: .top)
        }
    }
}
