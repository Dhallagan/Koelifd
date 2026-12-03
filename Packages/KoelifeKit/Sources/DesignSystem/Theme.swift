import SwiftUI

/// Koelife design tokens. See docs/design/design-system.md.
public enum Theme {
    public enum Colors {
        /// Near-black ground for the coach and the anti-vision.
        public static let ink = Color(red: 0.059, green: 0.059, blue: 0.063)
        /// Raised surface on ink.
        public static let inkRaised = Color(red: 0.15, green: 0.15, blue: 0.165)
        /// Warm paper for the vision and plans.
        public static let paper = Color(red: 0.961, green: 0.937, blue: 0.886)
        /// Brown text on paper.
        public static let paperInk = Color(red: 0.165, green: 0.133, blue: 0.094)
        public static let paperMuted = Color(red: 0.541, green: 0.416, blue: 0.243)
        /// The one accent: gold, for "toward the life you want".
        public static let gold = Color(red: 0.91, green: 0.761, blue: 0.478)
        /// Muted slate for "toward the life you refuse".
        public static let slate = Color(red: 0.227, green: 0.208, blue: 0.176)
        /// User message bubbles.
        public static let userBubble = Color(red: 0.039, green: 0.518, blue: 1.0)
        public static let coachBubble = Color(red: 0.149, green: 0.149, blue: 0.165)
        public static let done = Color(red: 0.188, green: 0.82, blue: 0.345)
        public static let textOnInk = Color(red: 0.949, green: 0.937, blue: 0.91)
        public static let mutedOnInk = Color(red: 0.66, green: 0.64, blue: 0.59)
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
        public static let bubble: CGFloat = 18
        public static let card: CGFloat = 20
    }
}

public extension Font {
    /// Serif display (New York) for questions, identity and headlines.
    static func display(_ style: Font.TextStyle = .largeTitle) -> Font {
        .system(style, design: .serif)
    }
}

/// Small uppercase label used above sections.
public struct Eyebrow: View {
    private let text: LocalizedStringKey
    private let color: Color

    public init(_ text: LocalizedStringKey, color: Color = Theme.Colors.mutedOnInk) {
        self.text = text
        self.color = color
    }

    public var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .tracking(1.4)
            .textCase(.uppercase)
            .foregroundStyle(color)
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
            Image(systemName: "exclamationmark.triangle.fill").accessibilityHidden(true)
            Text(message).font(.subheadline)
            Spacer(minLength: 0)
            Button(actionTitle, action: action).font(.subheadline.weight(.semibold))
        }
        .padding(Theme.Spacing.m)
        .background(.orange.opacity(0.18), in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

/// The gold/slate bar showing votes for each future.
public struct FuturesBar: View {
    private let forVision: Int
    private let forAntiVision: Int
    private let height: CGFloat

    public init(forVision: Int, forAntiVision: Int, height: CGFloat = 44) {
        self.forVision = forVision
        self.forAntiVision = forAntiVision
        self.height = height
    }

    public var body: some View {
        GeometryReader { proxy in
            let total = max(forVision + forAntiVision, 1)
            let visionWidth = forVision + forAntiVision == 0 ? proxy.size.width / 2 : proxy.size.width * CGFloat(forVision) / CGFloat(total)
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 10).fill(Theme.Colors.gold)
                    .frame(width: max(visionWidth - 3, 6))
                RoundedRectangle(cornerRadius: 10).fill(Theme.Colors.slate)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel("Votes")
        .accessibilityValue("\(forVision) for the life you want, \(forAntiVision) for the life you refuse")
    }
}
