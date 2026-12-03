import SwiftUI
import UIKit

/// Koelife design tokens, after Things 3. See docs/design/design-system.md.
/// White space, one blue for "yours to do", checkboxes for commitments, pies for progress,
/// blue headings with a hairline, notes in gray, and a Magic Plus to add.
public enum Theme {
    public enum Colors {
        public static let ground = Color(uiColor: .systemBackground)
        public static let card = adaptive(light: 0xFFFFFF, dark: 0x1C1C1E)
        public static let well = adaptive(light: 0xF4F4F6, dark: 0x1C1C1E)

        /// The one accent: checkboxes, headings, Magic Plus, progress pies, links.
        public static let accent = adaptive(light: 0x1A7CF2, dark: 0x4A9BFF)
        public static let onAccent = Color.white
        /// "Today" star and the vision.
        public static let star = adaptive(light: 0xF2B705, dark: 0xFFCC1A)
        /// Deadlines and due-today flags (never used for failure).
        public static let deadline = adaptive(light: 0xE5484D, dark: 0xFF6369)
        /// Logbook / kept history.
        public static let logbook = adaptive(light: 0x3FA84E, dark: 0x5BD06B)
        /// Moved to tomorrow, someday.
        public static let someday = adaptive(light: 0xA08C5B, dark: 0xC9B57F)
        /// Evening / anti-vision moon.
        public static let evening = adaptive(light: 0x5B6BD8, dark: 0x8A97FF)

        public static let checkboxStroke = adaptive(light: 0xC7C7CC, dark: 0x5A5A5E)
        public static let separator = Color(uiColor: .separator)

        public static let userBubble = adaptive(light: 0x1A7CF2, dark: 0x3A8BF5)
        public static let coachBubble = adaptive(light: 0xF4F4F6, dark: 0x1C1C1E)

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
    }
}

public extension Font {
    /// Screen title next to its colored icon ("★ Today").
    static let listTitle = Font.system(.title, weight: .bold)
    /// A to-do / commitment row.
    static let row = Font.body
    /// Notes under a title, the user's own words.
    static let notes = Font.callout
    /// Heading inside a list (blue, with a hairline).
    static let heading = Font.subheadline.weight(.semibold)
    /// Metadata: when, tags, counts.
    static let meta = Font.footnote
    /// Big questions in the reset.
    static let question = Font.title2.bold()
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

// MARK: Components

/// The state of a commitment's box.
public enum CheckState: Sendable, Equatable {
    case open, done, cancelled
}

/// Things-style checkbox: a small rounded square. Blue fill + check when done, × when dropped.
public struct Checkbox: View {
    private let state: CheckState
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 20

    public init(_ state: CheckState) { self.state = state }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.checkbox, style: .continuous)
        ZStack {
            switch state {
            case .open:
                shape.strokeBorder(Theme.Colors.checkboxStroke, lineWidth: 1.5)
            case .done:
                shape.fill(Theme.Colors.accent)
                Image(systemName: "checkmark").font(.system(size: size * 0.55, weight: .bold)).foregroundStyle(Theme.Colors.onAccent)
            case .cancelled:
                shape.strokeBorder(Theme.Colors.checkboxStroke, lineWidth: 1.5)
                Image(systemName: "xmark").font(.system(size: size * 0.5, weight: .bold)).foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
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
        if let size { _size = ScaledMetric(wrappedValue: size, relativeTo: .body) }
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
            path.addArc(center: center, radius: rect.width / 2, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * progress), clockwise: false)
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

/// A heading inside a list: blue text with a hairline beneath, like Things headings.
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

    public init(_ title: String, state: CheckState, toggle: (() -> Void)? = nil, @ViewBuilder meta: () -> Meta = { EmptyView() }) {
        self.title = title
        self.state = state
        self.toggle = toggle
        self.meta = meta()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.xs) {
            Button { toggle?() } label: {
                Checkbox(state).frame(width: 36, height: 36, alignment: .leading).contentShape(.rect)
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
            if let symbol { Image(systemName: symbol).imageScale(.small) }
            Text(text)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(color)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Theme.Colors.well, in: .rect(cornerRadius: Theme.Radius.tag, style: .continuous))
    }
}

/// The floating blue "+" in the bottom trailing corner (Magic Plus).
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
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.circle)
        .tint(Theme.Colors.accent)
        .accessibilityLabel(Text(label))
    }
}

/// An open to-do, Things style: a raised white card with a subtle shadow.
public struct OpenCard<Content: View>: View {
    private let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) { content }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Colors.card, in: .rect(cornerRadius: Theme.Radius.card, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 10, y: 3)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).strokeBorder(Theme.Colors.separator.opacity(0.5), lineWidth: 0.5)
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
