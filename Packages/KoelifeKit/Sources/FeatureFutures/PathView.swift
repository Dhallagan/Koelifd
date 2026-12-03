import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Your Path on the Two Futures screen: a route from where you are to where you're going.
struct PathSection: View {
    let store: LifeStore
    let edit: () -> Void

    var body: some View {
        Section {
            if let path = store.state.path {
                RouteCard(path: path)
                PathLegs(path: path, complete: store.completeJump, reopen: store.reopenJump)
            } else {
                ContentUnavailableView {
                    Label("Where do you want to be?", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                } description: {
                    Text("Like \"I want to be an investor.\" Koe maps the jumps from where you are, then checks in on the next one.")
                } actions: {
                    Button("Map my path", action: edit)
                        .buttonStyle(.glassProminent)
                        .accessibilityIdentifier("path.map")
                }
            }
        } header: {
            HStack {
                Text("Your Path")
                Spacer()
                if store.state.path != nil {
                    Button("Edit", action: edit).font(.subheadline).textCase(nil).accessibilityIdentifier("path.edit")
                }
            }
        }
    }
}

/// Now → Destination with a progress line, like a flight card.
struct RouteCard: View {
    let path: PathMap

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Now").font(.footnote).foregroundStyle(.secondary)
                    Text(path.startingPoint.isEmpty ? String(localized: "Today") : path.startingPoint).font(.headline).lineLimit(2)
                }
                Spacer(minLength: Theme.Spacing.l)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Destination").font(.footnote).foregroundStyle(.secondary)
                    Text(path.destination).font(.headline).multilineTextAlignment(.trailing).lineLimit(2)
                }
            }
            RouteLine(progress: progress)
                .frame(height: 16)
            if let index = currentIndex {
                Text("Jump \(Text("\(index + 1) of \(path.jumps.count)").font(.index))").font(.footnote).foregroundStyle(.secondary)
            } else if path.isComplete {
                StatusPill(.kept, String(localized: "Arrived"))
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Path from \(path.startingPoint) to \(path.destination)")
        .accessibilityValue("\(path.doneCount) of \(path.jumps.count) jumps made")
    }

    private var currentIndex: Int? { path.jumps.firstIndex { !$0.isDone } }

    /// Position of the current dot: halfway into the current leg.
    private var progress: Double {
        guard !path.jumps.isEmpty else { return 0 }
        if path.isComplete { return 1 }
        return (Double(path.doneCount) + 0.5) / Double(path.jumps.count)
    }
}

struct RouteLine: View {
    let progress: Double

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let mid = proxy.size.height / 2
            ZStack(alignment: .leading) {
                Capsule().fill(Color(uiColor: .separator)).frame(height: 2).offset(y: 0)
                Capsule().fill(Theme.Colors.signal).frame(width: width * progress, height: 2)
                Circle().fill(Theme.Colors.signal).frame(width: 10, height: 10)
                Circle().strokeBorder(Color(uiColor: .separator), lineWidth: 2).frame(width: 10, height: 10)
                    .offset(x: width - 10)
                Circle().fill(Theme.Colors.signal).frame(width: 12, height: 12)
                    .overlay { Circle().stroke(Theme.Colors.signalTint, lineWidth: 4) }
                    .offset(x: max(0, width * progress - 6))
            }
            .frame(height: proxy.size.height)
            .position(x: width / 2, y: mid)
        }
        .animation(.smooth(duration: 0.6), value: progress)
        .accessibilityHidden(true)
    }
}

/// The legs: numbered rows on a leading route line. The current leg expands into a card.
struct PathLegs: View {
    let path: PathMap
    let complete: (UUID) -> Void
    let reopen: (UUID) -> Void

    var body: some View {
        ForEach(Array(path.jumps.enumerated()), id: \.element.id) { index, jump in
            JumpRow(number: index + 1, jump: jump, isCurrent: jump.id == path.current?.id,
                    complete: { complete(jump.id) }, reopen: { reopen(jump.id) })
        }
        HStack(spacing: Theme.Spacing.m) {
            Image(systemName: "flag.checkered").frame(width: 20).foregroundStyle(path.isComplete ? Theme.Colors.signal : .secondary)
                .accessibilityHidden(true)
            Text(path.destination).font(.headline)
        }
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
            Image(systemName: jump.isDone ? "circle.fill" : isCurrent ? "smallcircle.filled.circle.fill" : "circle")
                .font(.footnote)
                .foregroundStyle(jump.isDone || isCurrent ? Theme.Colors.signal : Color(uiColor: .tertiaryLabel))
                .frame(width: 20)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack(spacing: Theme.Spacing.s) {
                    Text(String(format: "%02d", number)).font(.index).foregroundStyle(.secondary)
                    if jump.isDone {
                        Text("Made").font(.footnote.weight(.semibold)).foregroundStyle(Theme.Colors.signal)
                    } else if isCurrent {
                        Text("Current").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    }
                }
                Text(jump.title).font(.headline)
                    .foregroundStyle(jump.isDone ? .secondary : isCurrent ? .primary : .tertiary)
                if isCurrent {
                    if !jump.detail.isEmpty {
                        Text("You'll know when: \(jump.detail)").font(.footnote).foregroundStyle(.secondary)
                    }
                    if !jump.firstStep.isEmpty {
                        Text("**Next step:** \(jump.firstStep)").font(.subheadline).padding(.top, Theme.Spacing.xs)
                    }
                    Button(action: complete) {
                        Text("I made this jump").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .padding(.top, Theme.Spacing.s)
                    .accessibilityIdentifier("path.complete")
                }
            }
        }
        .padding(.vertical, isCurrent ? Theme.Spacing.s : 0)
        .contextMenu {
            if jump.isDone { Button("Not made yet", systemImage: "arrow.uturn.backward", action: reopen) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(jump.isDone ? "Made" : isCurrent ? "Current jump" : "Later")
        .accessibilityAction(named: jump.isDone ? "Not made yet" : "Mark made") { jump.isDone ? reopen() : complete() }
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
            .tint(Theme.Colors.signal)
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
