import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Your Path on the Two Futures screen: the jumps from where you are to the life you're building.
struct PathSection: View {
    let store: LifeStore
    let edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Text("Your Path").font(.display(.largeTitle)).accessibilityAddTraits(.isHeader)
                Spacer()
                if store.state.path != nil {
                    Button("Edit", action: edit).accessibilityIdentifier("path.edit")
                }
            }
            if let path = store.state.path {
                PathTimeline(path: path, complete: store.completeJump, reopen: store.reopenJump)
            } else {
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    Text("Where do you want to be, and what are the jumps to get there from today?")
                        .foregroundStyle(Theme.Colors.paperMuted)
                    Text("\"I want to be an investor.\" Koe maps the milestones and hoops in order, then checks in on the next one.")
                        .font(.footnote).foregroundStyle(Theme.Colors.paperMuted)
                    Button("Map my path", action: edit)
                        .buttonStyle(.glassProminent)
                        .tint(Theme.Colors.paperInk)
                        .accessibilityIdentifier("path.map")
                }
                .padding(Theme.Spacing.l)
                .background(.white, in: .rect(cornerRadius: 16))
            }
        }
    }
}

/// A vertical line of jumps: done ones filled gold, the current one outlined, later ones dim.
struct PathTimeline: View {
    let path: PathMap
    let complete: (UUID) -> Void
    let reopen: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            endpoint(label: "Today", text: path.startingPoint)
            ForEach(Array(path.jumps.enumerated()), id: \.element.id) { index, jump in
                JumpRow(number: index + 1, jump: jump, isCurrent: jump.id == path.current?.id,
                        complete: { complete(jump.id) }, reopen: { reopen(jump.id) })
            }
            endpoint(label: "Where you're going", text: path.destination, isGoal: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Path to \(path.destination), \(path.doneCount) of \(path.jumps.count) jumps done")
    }

    private func endpoint(label: LocalizedStringKey, text: String, isGoal: Bool = false) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Image(systemName: isGoal ? (path.isComplete ? "flag.checkered" : "flag") : "smallcircle.filled.circle")
                .frame(width: 28)
                .foregroundStyle(isGoal ? Theme.Colors.gold : Theme.Colors.paperMuted)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.caption.weight(.semibold)).textCase(.uppercase).foregroundStyle(Theme.Colors.paperMuted)
                Text(text.isEmpty ? "—" : text).font(isGoal ? .display(.title3) : .subheadline)
            }
        }
        .padding(.vertical, Theme.Spacing.s)
    }
}

struct JumpRow: View {
    let number: Int
    let jump: PathMap.Jump
    let isCurrent: Bool
    let complete: () -> Void
    let reopen: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            ZStack {
                Rectangle().fill(Theme.Colors.paperMuted.opacity(0.3)).frame(width: 2)
                Circle()
                    .fill(jump.isDone ? Theme.Colors.gold : Theme.Colors.paper)
                    .overlay {
                        Circle().strokeBorder(jump.isDone || isCurrent ? Theme.Colors.gold : Theme.Colors.paperMuted.opacity(0.5), lineWidth: 2)
                    }
                    .frame(width: 22, height: 22)
                    .overlay {
                        if jump.isDone { Image(systemName: "checkmark").font(.caption2.bold()).foregroundStyle(Theme.Colors.paperInk) }
                    }
            }
            .frame(width: 28)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("Jump \(number)").font(.caption).foregroundStyle(Theme.Colors.paperMuted)
                Text(jump.title).font(.headline).strikethrough(jump.isDone, color: Theme.Colors.paperMuted)
                if !jump.detail.isEmpty && !jump.isDone {
                    Text(jump.detail).font(.footnote).foregroundStyle(Theme.Colors.paperMuted)
                }
                if isCurrent {
                    if !jump.firstStep.isEmpty {
                        Label("Next: \(jump.firstStep)", systemImage: "arrow.turn.down.right")
                            .font(.footnote.weight(.semibold))
                    }
                    Button("I made this jump", action: complete)
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.Colors.paperInk)
                        .controlSize(.small)
                        .padding(.top, Theme.Spacing.xs)
                        .accessibilityIdentifier("path.complete")
                }
            }
            .padding(.vertical, Theme.Spacing.s)
            .padding(isCurrent ? Theme.Spacing.m : 0)
            .background(isCurrent ? AnyShapeStyle(.white) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 14))
            .opacity(!jump.isDone && !isCurrent ? 0.7 : 1)
        }
        .contextMenu {
            if jump.isDone { Button("Not done yet", systemImage: "arrow.uturn.backward", action: reopen) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(jump.isDone ? "Done" : isCurrent ? "Current jump" : "Later")
        .accessibilityAction(named: jump.isDone ? "Not done yet" : "Mark done") { jump.isDone ? reopen() : complete() }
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

    init(store: LifeStore, existing: PathMap?) {
        self.store = store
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
                }
                Section("Where are you today?") {
                    TextField("Product manager, $40k saved, no deal flow", text: $startingPoint, axis: .vertical)
                        .accessibilityIdentifier("path.start")
                }
                Section {
                    Button {
                        Task {
                            let (path, message) = await store.draftPath(destination: destination, startingPoint: startingPoint)
                            draft = path
                            notice = message
                        }
                    } label: {
                        Label(store.isThinking ? "Mapping the jumps…" : (draft == nil ? "Map my jumps" : "Map it again"), systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    }
                    .disabled(destination.trimmingCharacters(in: .whitespaces).isEmpty || store.isThinking)
                    .accessibilityIdentifier("path.draft")
                } footer: {
                    if let notice { Text(notice) }
                    else if !store.aiAvailable { Text("On-device AI isn't available here, so you'll get a template to make your own.") }
                }
                if draft != nil {
                    jumpsSection
                }
            }
            .navigationTitle("Your Path")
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

    @ViewBuilder private var jumpsSection: some View {
        Section {
            ForEach(Binding(get: { draft?.jumps ?? [] }, set: { draft?.jumps = $0 }), editActions: [.delete, .move]) { $jump in
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    TextField("Jump", text: $jump.title, axis: .vertical).font(.headline)
                    TextField("How you'll know it's done", text: $jump.detail, axis: .vertical).font(.footnote)
                    TextField("First step, with a when", text: $jump.firstStep, axis: .vertical).font(.footnote)
                        .foregroundStyle(Theme.Colors.paperMuted)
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
