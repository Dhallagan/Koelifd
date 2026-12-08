import Core
import DesignSystem
import SwiftUI
import VoiceInput

// MARK: Pieces

/// The front door on a first open: the engraved well, the name, one line of what Koelife does,
/// and two ways in. Our own words, never anyone else's name.
struct WelcomeStep: View {
    let start: () -> Void
    let importFromAI: () -> Void
    let skip: () -> Void

    var body: some View {
        ScrollView {
            // The engraved well (App/Assets.xcassets/ResetHero). Fixed height with the image as an
            // overlay, so the fill never widens the scroll content past the screen.
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 380)
                .overlay {
                    Image("ResetHero").resizable().scaledToFill()
                }
                .clipped()
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                Text("Koelife")
                    .font(.system(.largeTitle, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("welcome.title")
                Text("Two futures are in front of you. Pick one, and Koe holds you to it, one small move a day.")
                    .font(.notes)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.xxl)
        }
        .ignoresSafeArea(edges: .top)
        .scrollEdgeEffectStyle(.hard, for: .bottom)
        .safeAreaInset(edge: .bottom) {
            BottomBar {
                Button(action: start) {
                    Text("Start your journey").frame(maxWidth: .infinity)
                }
                .inkButton()
                .controlSize(.large)
                .accessibilityIdentifier("welcome.start")
                Button(action: importFromAI) {
                    Label("Start with what ChatGPT or Claude knows", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                }
                .accessibilityHint(Text("Copy a prompt to your AI and paste its answer here"))
                .accessibilityIdentifier("welcome.import")
                Button("Skip, I already know my plan", action: skip)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("reset.skip")
            }
        }
        .background(Theme.Colors.ground)
    }
}

/// One tap-to-pick question: chips, up to three, plus "Say it your way".
struct PickStep: View {
    let index: Int
    let title: LocalizedStringKey
    let options: [JumpOption]
    @Binding var picks: [String]
    @Binding var own: String
    let showsHero: Bool
    let next: () -> Void
    let back: (() -> Void)?
    let skip: (() -> Void)?
    /// "Let ChatGPT or Claude fill this in" (spec 0004); nil hides the row.
    var importFromAI: (() -> Void)?
    var hasImported = false
    @State private var showingOwn = false

    private var canGoOn: Bool {
        !picks.isEmpty || !own.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            if showsHero {
                // The engraved well (App/Assets.xcassets/ResetHero). Fixed height with the image as an
                // overlay, so the fill never widens the scroll content past the screen.
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 220)
                    .overlay {
                        Image("ResetHero").resizable().scaledToFill()
                    }
                    .clipped()
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 0) {
                StepHeader(index: index)
                Text(title)
                    .font(.question)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Theme.Spacing.l)
                    .accessibilityAddTraits(.isHeader)
                Text("Pick up to three.")
                    .font(.notes)
                    .foregroundStyle(.secondary)
                    .padding(.top, Theme.Spacing.s)
                FlowLayout(spacing: Theme.Spacing.s) {
                    ForEach(options) { option in
                        let isOn = picks.contains(option.id)
                        PickChip(option.label, isOn: isOn) { toggle(option.id) }
                            .disabled(!isOn && picks.count >= Jump.maxPicks)
                            .accessibilityIdentifier("jump.pick.\(option.id)")
                    }
                    PickChip(String(localized: "Say it your way"), symbol: "mic", isOn: showingOwn, dashed: true) {
                        showingOwn.toggle()
                    }
                    .accessibilityIdentifier("jump.pick.own")
                }
                .padding(.top, Theme.Spacing.xl)
                if showingOwn {
                    OwnWords(text: $own, placeholder: "In your own words", id: "jump.own.\(index)")
                        .padding(.top, Theme.Spacing.l)
                }
                if let importFromAI {
                    ImportRow(hasImported: hasImported, action: importFromAI)
                        .padding(.top, Theme.Spacing.xl)
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, showsHero ? Theme.Spacing.xl : Theme.Spacing.l)
        }
        .ignoresSafeArea(edges: showsHero ? .top : [])
        .scrollDismissesKeyboard(.interactively)
        .scrollEdgeEffectStyle(.hard, for: .bottom)
        .safeAreaInset(edge: .bottom) {
            BottomBar {
                Button(action: next) {
                    Text("Next").frame(maxWidth: .infinity)
                }
                .inkButton()
                .controlSize(.large)
                .disabled(!canGoOn)
                .accessibilityIdentifier("jump.next")
                if let back {
                    Button("Back", action: back).font(.subheadline).foregroundStyle(.secondary)
                } else if let skip {
                    Button("Skip, I already know my plan", action: skip)
                        .font(.subheadline)
                        .accessibilityIdentifier("reset.skip")
                }
            }
        }
        .onAppear { showingOwn = showingOwn || !own.isEmpty }
    }

    private func toggle(_ id: String) {
        if let index = picks.firstIndex(of: id) {
            picks.remove(at: index)
        } else if picks.count < Jump.maxPicks {
            picks.append(id)
        }
    }
}

struct StepHeader: View {
    let index: Int

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            Text("Two futures").font(.meta.weight(.semibold))
            DotPager(index: index, count: 3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Two futures, step \(index + 1) of 3"))
    }
}

struct PickChip: View {
    let label: String
    var symbol: String?
    let isOn: Bool
    var dashed = false
    let action: () -> Void

    init(_ label: String, symbol: String? = nil, isOn: Bool, dashed: Bool = false, action: @escaping () -> Void) {
        self.label = label
        self.symbol = symbol
        self.isOn = isOn
        self.dashed = dashed
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.xs) {
                if let symbol {
                    Image(systemName: symbol)
                }
                Text(label)
            }
            .font(.callout)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(isOn ? Theme.Colors.onAccent : Theme.Colors.accent)
            .background(isOn ? Theme.Colors.accent : Theme.Colors.card, in: .capsule)
            .overlay {
                Capsule().strokeBorder(
                    isOn ? Color.clear : Theme.Colors.checkboxStroke,
                    style: StrokeStyle(lineWidth: 1.2, dash: dashed ? [4, 3] : [])
                )
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: isOn)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Optional own words, typed or spoken.
struct OwnWords: View {
    @Binding var text: String
    let placeholder: LocalizedStringKey
    let id: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            DictateButton(text: $text, id: id)
            TextField(placeholder, text: $text, axis: .vertical)
                .lineLimit(1 ... 4)
                .padding(Theme.Spacing.m)
                .background(Theme.Colors.card, in: .rect(cornerRadius: Theme.Radius.card))
                .accessibilityIdentifier(id)
        }
    }
}

/// The jump's way in to the ChatGPT/Claude import: optional, under the chips, never in the way.
struct ImportRow: View {
    let hasImported: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                Image(systemName: hasImported ? "checkmark.circle.fill" : "sparkles")
                    .foregroundStyle(Theme.Colors.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(hasImported ? "Koe read what your AI knows" : "Use ChatGPT or Claude a lot?")
                        .font(.subheadline.weight(.semibold))
                    Text(
                        hasImported
                            ? "Its moves for the next 24 hours are in your first-move list."
                            : "Let it tell Koe what it already knows about you. About a minute."
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary).accessibilityHidden(true)
            }
            .padding(Theme.Spacing.l)
            .background(Theme.Colors.card, in: .rect(cornerRadius: Theme.Radius.card))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("jump.import")
    }
}

struct BottomBar<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: Theme.Spacing.m) { content }
            .padding()
            .background(Theme.Colors.ground.ignoresSafeArea(edges: .bottom))
    }
}

/// Wraps chips onto as many lines as they need.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                let fitted = ProposedViewSize(width: min(size.width, bounds.width), height: size.height)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: fitted)
                x += min(size.width, bounds.width) + spacing
            }
            y += row.height + spacing
        }
    }

    struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            let itemWidth = min(size.width, width)
            if !row.indices.isEmpty, row.width + spacing + itemWidth > width {
                rows.append(row)
                row = Row()
            }
            row.width += (row.indices.isEmpty ? 0 : spacing) + itemWidth
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty {
            rows.append(row)
        }
        return rows
    }
}

/// A lock-screen preview of the first check-in, in the user's own words.
struct NotificationPreview: View {
    let question: String
    let time: String

    var body: some View {
        VStack(spacing: Theme.Spacing.xl) {
            Text(time)
                .font(.system(size: 64, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                HStack(alignment: .top, spacing: Theme.Spacing.m) {
                    StatusTile(.checking, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text("Koe").font(.subheadline.weight(.semibold))
                            Spacer()
                            Text("now").font(.footnote).foregroundStyle(.secondary)
                        }
                        Text(question).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack(spacing: Theme.Spacing.s) {
                    ForEach([String(localized: "Done"), String(localized: "Tomorrow"), String(localized: "Drop")], id: \.self) { title in
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Theme.Spacing.s)
                            .background(.black.opacity(0.06), in: .rect(cornerRadius: 12))
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .foregroundStyle(Color(white: 0.1))
            .background(Color(white: 0.96).opacity(0.92), in: .rect(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, Theme.Spacing.l)
        }
        .padding(.top, Theme.Spacing.xxl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Preview of Koe's check-in at \(time): \(question)"))
    }
}

/// The aha: your two futures in your own picks. Also the image that's shared.
struct JumpCard: View {
    let identity: String
    let newYou: String
    let oldYou: String
    let firstMove: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !identity.isEmpty {
                Text(identity)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            FuturesLines()
                .frame(height: 130)
                .padding(.top, Theme.Spacing.l)
                .accessibilityHidden(true)
            Line(filled: true, title: String(localized: "New you"), text: newYou)
                .padding(.top, Theme.Spacing.l)
            if !oldYou.isEmpty {
                Line(filled: false, title: String(localized: "Old you"), text: oldYou)
                    .padding(.top, Theme.Spacing.m)
            }
            if !firstMove.isEmpty {
                ListHeading("First move")
                TodoRow(firstMove, state: .open) { EmptyView() }
            }
            Text("Two futures. Pick one. · Koelife")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, Theme.Spacing.l)
        }
        .padding(22)
        .frame(maxWidth: 380, alignment: .leading)
        .background(Theme.Colors.card, in: .rect(cornerRadius: 20, style: .continuous))
    }

    @MainActor
    func rendered() -> Image? {
        let content = frame(width: 360)
            .padding(20)
            .background(Theme.Colors.well)
            .environment(\.colorScheme, .light)
            .environment(\.dynamicTypeSize, .large)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

    struct Line: View {
        let filled: Bool
        let title: String
        let text: String

        var body: some View {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
                Circle()
                    .strokeBorder(Theme.Colors.someday, style: StrokeStyle(lineWidth: 2, dash: filled ? [] : [3, 3]))
                    .background(Circle().fill(filled ? Theme.Colors.accent : .clear))
                    .frame(width: 14, height: 14)
                    .alignmentGuide(.firstTextBaseline) { $0.height * 0.85 }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(text).font(.notes).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// Today, then two lines: the dotted climb you choose and the dashed slide of autopilot.
struct FuturesLines: View {
    var body: some View {
        Canvas { context, size in
            let start = CGPoint(x: 6, y: size.height * 0.68)
            var climb = Path()
            climb.move(to: start)
            climb.addCurve(
                to: CGPoint(x: size.width - 10, y: 10),
                control1: CGPoint(x: size.width * 0.4, y: size.height * 0.62),
                control2: CGPoint(x: size.width * 0.7, y: size.height * 0.3)
            )
            context.stroke(climb, with: .color(Theme.Colors.accent), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [0.5, 7]))
            var slide = Path()
            slide.move(to: start)
            slide.addLine(to: CGPoint(x: size.width - 10, y: size.height - 8))
            context.stroke(slide, with: .color(Theme.Colors.someday), style: StrokeStyle(lineWidth: 2, dash: [7, 6]))
            context.fill(Path(ellipseIn: CGRect(x: start.x - 6, y: start.y - 6, width: 12, height: 12)), with: .color(Theme.Colors.accent))
            let goal = CGRect(x: size.width - 19, y: 1, width: 18, height: 18)
            context.fill(Path(roundedRect: goal, cornerRadius: 4), with: .color(Theme.Colors.card))
            context.stroke(Path(roundedRect: goal, cornerRadius: 4), with: .color(Theme.Colors.accent), lineWidth: 2)
            context.draw(Text("Today").font(.caption2.weight(.semibold)), at: CGPoint(x: start.x + 2, y: start.y - 16), anchor: .leading)
            context.draw(
                Text("Autopilot").font(.caption2).foregroundStyle(Theme.Colors.someday),
                at: CGPoint(x: size.width - 12, y: size.height - 22), anchor: .trailing
            )
        }
    }
}
