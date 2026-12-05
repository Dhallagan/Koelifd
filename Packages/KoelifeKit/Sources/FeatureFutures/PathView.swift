import Core
import DesignSystem
import LifeKit
import SwiftUI
import VoiceInput

struct PathRoute: Hashable {}

/// Your Path on Two Futures, shown like a Things project row: a pie, the destination, the next jump.
struct PathProjectRow: View {
    let store: LifeStore
    let edit: () -> Void

    var body: some View {
        if let path = store.state.path {
            NavigationLink(value: PathRoute()) {
                HStack(alignment: .top, spacing: Theme.Spacing.m) {
                    ProgressPie(path.progress, size: 22).padding(.top, 2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(path.destination).font(.body.weight(.semibold)).foregroundStyle(.primary).multilineTextAlignment(.leading)
                        if let next = path.current {
                            Text("Next: \(next.title)").font(.meta).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        }
                        Text("\(path.doneCount) of \(path.jumps.count) jumps").font(.meta).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .padding(.vertical, Theme.Spacing.m)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("path.open")
        } else {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text(
                    "Where do you want to be? Like \"I want to be an investor.\" Koe maps the jumps from where you are, then checks in on the next one."
                )
                .font(.notes)
                .foregroundStyle(.secondary)
                Button("Map my path", systemImage: "plus", action: edit)
                    .font(.body.weight(.semibold))
                    .accessibilityIdentifier("path.map")
            }
            .padding(.top, Theme.Spacing.s)
        }
    }
}

/// The path as a Things project: title with a pie, notes, then the jumps as to-dos.
/// The current jump is open, showing its notes and first step.
struct PathDetailView: View {
    let store: LifeStore
    let edit: () -> Void

    var body: some View {
        ScrollView {
            if let path = store.state.path {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: Theme.Spacing.s) {
                        ProgressPie(path.progress, size: 26).padding(.top, 4)
                        Text(path.destination).font(.listTitle).accessibilityAddTraits(.isHeader)
                    }
                    if !path.startingPoint.isEmpty {
                        Text("From: \(path.startingPoint)").font(.notes).foregroundStyle(.secondary).padding(.top, Theme.Spacing.s)
                    }
                    ListHeading("Jumps") {
                        Text("\(path.doneCount) of \(path.jumps.count)").font(.meta).foregroundStyle(.secondary)
                    }
                    ForEach(Array(path.jumps.enumerated()), id: \.element.id) { index, jump in
                        JumpRow(
                            number: index + 1,
                            jump: jump,
                            isCurrent: jump.id == path.current?.id,
                            complete: { store.completeJump(jump.id) },
                            reopen: { store.reopenJump(jump.id) }
                        )
                    }
                    Label(path.isComplete ? "You're there." : "Then you're there.", systemImage: "flag.checkered")
                        .font(.notes)
                        .foregroundStyle(.secondary)
                        .padding(.top, Theme.Spacing.l)
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.bottom, Theme.Spacing.xxl)
            }
        }
        .background(Theme.Colors.ground)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button("Edit", action: edit).accessibilityIdentifier("path.edit") }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct JumpRow: View {
    let number: Int
    let jump: PathMap.Jump
    let isCurrent: Bool
    let complete: () -> Void
    let reopen: () -> Void

    var body: some View {
        Group {
            if isCurrent {
                OpenCard {
                    TodoRow(jump.title, state: .open, toggle: complete) {
                        if !jump.detail.isEmpty {
                            Text(jump.detail).font(.notes).foregroundStyle(.secondary)
                        }
                    }
                    if !jump.firstStep.isEmpty {
                        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                            Image(systemName: "circle").font(.caption).foregroundStyle(Theme.Colors.checkboxStroke)
                            Text(jump.firstStep).font(.subheadline)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("First step: \(jump.firstStep)")
                    }
                    HStack(spacing: Theme.Spacing.xs) {
                        Tag(String(localized: "Jump \(number)"))
                        Tag(String(localized: "Koe checks in"), symbol: "bell")
                    }
                    Button { complete() } label: {
                        Text("I made this jump").frame(maxWidth: .infinity)
                    }
                    .inkButton()
                    .accessibilityIdentifier("path.complete")
                }
                .padding(.vertical, Theme.Spacing.s)
            } else {
                TodoRow(jump.title, state: jump.isDone ? .done : .open, toggle: jump.isDone ? reopen : nil) {
                    if !jump.isDone, !jump.detail.isEmpty {
                        Text(jump.detail).font(.meta).foregroundStyle(.tertiary).lineLimit(1)
                    }
                }
                .opacity(jump.isDone ? 1 : 0.75)
            }
        }
        .accessibilityValue(jump.isDone ? "Made" : isCurrent ? "Current jump" : "Later")
    }
}

/// Two steps: say where you are and where you're going, then edit the jumps Koe maps.
struct PathEditor: View {
    let store: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State private var destination: String
    @State private var startingPoint: String
    @State private var draft: PathMap?
    @State private var notice: String?
    /// The goal the jumps were mapped for, to notice when the goal changes under them.
    @State private var mappedFor: String?

    init(store: LifeStore, existing: PathMap?) {
        self.store = store
        _mappedFor = State(initialValue: existing?.destination)
        _destination = State(initialValue: existing?.destination ?? store.state.direction.yearGoal)
        _startingPoint = State(initialValue: existing?.startingPoint ?? "")
        _draft = State(initialValue: existing)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Where do you want to be?") {
                    TextField("An angel investor writing my own checks", text: $destination, axis: .vertical)
                        .accessibilityIdentifier("path.destination")
                    DictateButton(text: $destination, id: "path.destination")
                }
                Section("Where are you today?") {
                    TextField("Product manager, $40k saved, no deal flow", text: $startingPoint, axis: .vertical)
                        .accessibilityIdentifier("path.start")
                    DictateButton(text: $startingPoint, id: "path.start")
                }
                Section {
                    Button {
                        Task {
                            let (path, message) = await store.draftPath(destination: destination, startingPoint: startingPoint)
                            draft = path
                            notice = message
                            // The goal this request mapped, even if the field changed while it ran.
                            mappedFor = path.destination
                        }
                    } label: {
                        Label(
                            store.isThinking ? "Mapping the jumps…" : (draft == nil ? "Map my jumps" : "Map it again"),
                            systemImage: "point.topleft.down.to.point.bottomright.curvepath"
                        )
                    }
                    .disabled(destination.trimmingCharacters(in: .whitespaces).isEmpty || store.isThinking)
                    .accessibilityIdentifier("path.draft")
                } footer: {
                    if isStale, let mappedFor {
                        // Jumps for one goal saved under another read as nonsense (angel-investor jumps under "CTO").
                        Text("These jumps were mapped for “\(mappedFor)”. Tap Map it again so they fit your new goal, or edit them below.")
                            .foregroundStyle(Theme.Colors.deadline)
                            .accessibilityIdentifier("path.stale")
                    } else if let notice {
                        Text(notice)
                    } else if !store.pathAIAvailable {
                        Text("On-device AI isn't available here, so you'll get a template to make your own.")
                    } else if store.pathUsesClaude, store.state.settings.aiHelpEnabled {
                        // Privacy: say exactly what leaves the phone before it does (ADR 0003).
                        Text("""
                        Map it sends your goal, where you are, and your vision, identity and year goal \
                        to Claude to find how people made this move. Nothing else leaves this iPhone.
                        """)
                        .accessibilityIdentifier("path.claude-note")
                    }
                }
                if draft != nil {
                    jumpsSection
                }
            }
            .navigationTitle("Your Path")
            .tint(Theme.Colors.accent)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(draft?.jumps.contains { !$0.title.isEmpty } != true)
                        .accessibilityIdentifier("path.save")
                }
            }
        }
    }

    private var jumpsSection: some View {
        Section {
            ForEach(Binding(get: { draft?.jumps ?? [] }, set: { draft?.jumps = $0 }), editActions: [.delete, .move]) { $jump in
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    TextField("Jump", text: $jump.title, axis: .vertical).font(.headline)
                    TextField("How you'll know it's done", text: $jump.detail, axis: .vertical).font(.footnote)
                    TextField("First step, with a when", text: $jump.firstStep, axis: .vertical).font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, Theme.Spacing.xs)
            }
            if (draft?.jumps.count ?? 0) < PathMap.maxJumps {
                Button("Add a jump") { draft?.jumps.append(.init(title: "")) }
            }
        } header: {
            Text("The jumps, in order")
        } footer: {
            Text("Koe checks in on the first step of the next jump. Drag to reorder.")
        }
    }

    /// The goal was changed (not just retyped) since the jumps were mapped.
    private var isStale: Bool {
        guard draft != nil, let mappedFor else { return false }
        let normalize = { (text: String) in text.lowercased().filter { $0.isLetter || $0.isNumber } }
        return normalize(mappedFor) != normalize(destination)
    }

    private func save() {
        guard var path = draft else { return }
        path.destination = destination
        path.startingPoint = startingPoint
        store.savePath(path)
        dismiss()
    }
}

#Preview("Path editor, empty") {
    PathEditor(store: .preview(), existing: nil)
}
