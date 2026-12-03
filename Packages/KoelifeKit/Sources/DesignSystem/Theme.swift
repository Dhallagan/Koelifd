import SwiftUI
import UIKit

/// Koelife design tokens ("Flight Plan"). See docs/design/design-system.md.
/// Color is status, never decoration: signal = kept / toward, moved = Tomorrow, away = dropped / refused.
public enum Theme {
    public enum Colors {
        public static let ground = Color(uiColor: .systemBackground)
        public static let groundGrouped = Color(uiColor: .systemGroupedBackground)
        public static let surface = Color(uiColor: .secondarySystemGroupedBackground)
        public static let surfaceRaised = adaptive(light: 0xF2F2F7, dark: 0x2C2C2E)

        /// Kept, toward the life you want, primary tint.
        public static let signal = adaptive(light: 0x007A4D, dark: 0x2EE08A, lightHighContrast: 0x005C3A)
        public static let onSignal = adaptive(light: 0xFFFFFF, dark: 0x0B0B0C)
        public static let signalTint = adaptive(light: 0xE3F5EC, dark: 0x0F2A1D)
        /// Tomorrow / moved.
        public static let moved = adaptive(light: 0xA35C00, dark: 0xFFB340)
        public static let movedTint = adaptive(light: 0xFFF3E0, dark: 0x2E2210)
        /// Dropped, and votes for the life you refuse.
        public static let away = adaptive(light: 0x6C6C70, dark: 0x8E8E93, lightHighContrast: 0x48484A)
        public static let awayTint = Color(uiColor: .systemFill)

        public static let userBubble = adaptive(light: 0x1C1C1E, dark: 0xE5E5EA)
        public static let onUserBubble = adaptive(light: 0xFFFFFF, dark: 0x0B0B0C)
        public static let coachBubble = adaptive(light: 0xF2F2F7, dark: 0x1C1C1E)
        public static let onCoachBubble = Color(uiColor: .label)

        /// Share card only: fixed in both appearances.
        public static let shareGround = Color(hex: 0x2EE08A)
        public static let shareInk = Color(hex: 0x0B0B0C)

        static func adaptive(light: UInt32, dark: UInt32, lightHighContrast: UInt32? = nil) -> Color {
            Color(uiColor: UIColor { traits in
                if traits.userInterfaceStyle == .dark { return UIColor(hex: dark) }
                if traits.accessibilityContrast == .high, let lightHighContrast { return UIColor(hex: lightHighContrast) }
                return UIColor(hex: light)
            })
        }
    }

    public enum Spacing {
        public static let xs: CGFloat = 4
        public static let s: CGFloat = 8
        public static let m: CGFloat = 12
        public static let l: CGFloat = 16
        public static let xl: CGFloat = 24
        public static let xxl: CGFloat = 32
        public static let xxxl: CGFloat = 48
    }

    public enum Radius {
        public static let bubble: CGFloat = 20
        public static let bubbleTail: CGFloat = 6
        public static let card: CGFloat = 22
        public static let field: CGFloat = 12
        public static let dayCell: CGFloat = 6
        public static let shareCard: CGFloat = 32
    }
}

public extension Font {
    /// Reset and interrupt questions, empty-state headlines.
    static let question = Font.title.bold()
    /// The user's own words shown back (vision, anti-vision, identity).
    static let userWords = Font.title3
    /// Sentence-case section label. Replaces uppercase tracked eyebrows.
    static let label = Font.subheadline.weight(.semibold)
    /// Counts like "3 of 4".
    static let figure = Font.title2.bold().monospacedDigit()
    /// Jump numbers, times and dates.
    static let index = Font.system(.footnote, design: .monospaced).weight(.medium)
}

extension Color {
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1
        )
    }
}

/// Sentence-case section label (subheadline semibold, secondary).
public struct SectionLabel: View {
    private let text: LocalizedStringKey
    public init(_ text: LocalizedStringKey) { self.text = text }
    public var body: some View {
        Text(text).font(.label).foregroundStyle(.secondary)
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
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.Colors.moved).accessibilityHidden(true)
            Text(message).font(.subheadline)
            Spacer(minLength: 0)
            Button(actionTitle, action: action).font(.subheadline.weight(.semibold))
        }
        .padding(Theme.Spacing.m)
        .background(Theme.Colors.movedTint, in: .rect(cornerRadius: Theme.Radius.field))
        .accessibilityElement(children: .combine)
    }
}

/// A commitment's status, always a glyph plus a word so color is never the only signal.
public enum StatusKind: Sendable {
    case kept, moved, dropped, open

    public var symbol: String {
        switch self {
        case .kept: "checkmark.circle.fill"
        case .moved: "arrow.uturn.forward.circle"
        case .dropped: "minus.circle"
        case .open: "circle"
        }
    }

    public var color: Color {
        switch self {
        case .kept: Theme.Colors.signal
        case .moved: Theme.Colors.moved
        case .dropped: Theme.Colors.away
        case .open: Color(uiColor: .tertiaryLabel)
        }
    }

    public var tint: Color {
        switch self {
        case .kept: Theme.Colors.signalTint
        case .moved: Theme.Colors.movedTint
        case .dropped, .open: Theme.Colors.awayTint
        }
    }
}

/// Trailing status pill: "✓ Kept · 12 days".
public struct StatusPill: View {
    private let kind: StatusKind
    private let text: String
    public init(_ kind: StatusKind, _ text: String) {
        self.kind = kind
        self.text = text
    }
    public var body: some View {
        Label(text, systemImage: kind.symbol)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(kind.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(kind.tint, in: .capsule)
    }
}

/// One day in the week strip: toward, away, mixed, or not yet.
public enum DayVote: Sendable, Equatable {
    case toward, away, mixed, empty
}

/// Seven 28-pt cells, M–S: the week at a glance (Two Futures and the share card).
public struct WeekStrip: View {
    private let days: [(label: String, vote: DayVote)]
    private let ink: Color?
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 32

    /// `ink` draws a single-color version (share card): filled = toward, outlined = anything else.
    public init(days: [(label: String, vote: DayVote)], ink: Color? = nil) {
        self.days = days
        self.ink = ink
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                VStack(spacing: Theme.Spacing.xs) {
                    cell(day.vote).frame(width: size, height: size)
                    if ink == nil {
                        Text(day.label).font(.index).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel(day.label)
                .accessibilityValue(description(day.vote))
            }
        }
    }

    @ViewBuilder private func cell(_ vote: DayVote) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.dayCell, style: .continuous)
        if let ink {
            if vote == .toward || vote == .mixed { shape.fill(ink) } else { shape.strokeBorder(ink, lineWidth: 2) }
        } else {
            switch vote {
            case .toward:
                shape.fill(Theme.Colors.signal).overlay {
                    Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(Theme.Colors.onSignal)
                }
            case .away: shape.fill(Theme.Colors.away)
            case .mixed:
                shape.fill(Theme.Colors.away).overlay(alignment: .leading) {
                    GeometryReader { proxy in Rectangle().fill(Theme.Colors.signal).frame(width: proxy.size.width / 2) }
                }
                .clipShape(shape)
            case .empty: shape.strokeBorder(Color(uiColor: .separator), lineWidth: 1.5)
            }
        }
    }

    private func description(_ vote: DayVote) -> String {
        switch vote {
        case .toward: String(localized: "Toward")
        case .away: String(localized: "Away")
        case .mixed: String(localized: "Mixed")
        case .empty: String(localized: "No votes")
        }
    }
}
