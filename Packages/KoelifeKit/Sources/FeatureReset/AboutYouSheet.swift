import Core
import DesignSystem
import LifeKit
import SwiftUI
import UIKit

/// "Copy this into ChatGPT or Claude" (spec 0004). Koelife can't read another app's memory, so the
/// person carries it over: copy (or share) our prompt into their assistant, then paste its reply here.
/// Opened from the jump's first step and, later, from the coach's toolbar.
public struct AboutYouSheet: View {
    let store: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State private var pasted = ""
    @State private var copied = false
    @State private var replacing = false
    @State private var notice: String?

    public init(store: LifeStore) {
        self.store = store
    }

    private var existing: AboutYou? {
        store.state.aboutYou
    }

    private var canSave: Bool {
        !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    if let existing, !replacing {
                        summary(existing)
                    } else {
                        intro
                        promptCard
                        pasteArea
                    }
                    // Once applied, its vision, identity and year goal are your plan, and Map my path sends
                    // those to Claude (ADR 0003). Say so here, not only on the path screen.
                    Label(
                        """
                        Stays on this iPhone. Koe reads it on device to help you plan. If you set up Koe with it, \
                        Map my path can send your vision, identity and year goal to Claude, as that screen says.
                        """,
                        systemImage: "lock"
                    )
                        .font(.meta)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("about.privacy")
                }
                .padding(Theme.Spacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.Colors.ground)
            .navigationTitle("What your AI knows")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }.accessibilityIdentifier("about.close")
                }
                if existing == nil || replacing {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Use this", action: save)
                            .disabled(!canSave)
                            .accessibilityIdentifier("about.save")
                    }
                }
            }
        }
        .tint(Theme.Colors.accent)
    }

    // MARK: Import

    private var intro: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Your AI already knows you. Let it fill in the blanks.")
                .font(.question)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("1. Send this prompt to ChatGPT or Claude.\n2. Copy its answer.\n3. Paste it here.")
                .font(.notes)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ScrollView {
                Text(AboutYouImport.prompt)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 160)
            .accessibilityIdentifier("about.prompt")
            HStack(spacing: Theme.Spacing.m) {
                Button {
                    UIPasteboard.general.string = AboutYouImport.prompt
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy the prompt", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .frame(maxWidth: .infinity)
                }
                .inkButton()
                .accessibilityIdentifier("about.copy")
                // ChatGPT and Claude both take shared text, so this skips the copy step.
                ShareLink(item: AboutYouImport.prompt) {
                    Label("Send", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Send the prompt to ChatGPT or Claude")
                .accessibilityIdentifier("about.share")
            }
            .controlSize(.large)
            HStack(spacing: Theme.Spacing.l) {
                if let url = URL(string: "https://chatgpt.com") {
                    Link("Open ChatGPT", destination: url).accessibilityIdentifier("about.open.chatgpt")
                }
                if let url = URL(string: "https://claude.ai/new") {
                    Link("Open Claude", destination: url).accessibilityIdentifier("about.open.claude")
                }
            }
            .font(.subheadline)
        }
        .padding(Theme.Spacing.l)
        .background(Theme.Colors.card, in: .rect(cornerRadius: Theme.Radius.card))
    }

    private var pasteArea: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack {
                Text("Its answer").font(.headline)
                Spacer()
                // PasteButton reads the clipboard without the "Allow Paste" prompt.
                PasteButton(payloadType: String.self) { strings in
                    pasted = strings.joined(separator: "\n")
                    notice = nil
                }
                .buttonBorderShape(.capsule)
                .labelStyle(.titleAndIcon)
                .accessibilityIdentifier("about.paste")
            }
            TextField("Paste the whole answer here", text: $pasted, axis: .vertical)
                .lineLimit(6 ... 14)
                .padding(Theme.Spacing.m)
                .background(Theme.Colors.card, in: .rect(cornerRadius: Theme.Radius.card))
                .accessibilityIdentifier("about.answer")
            if let notice {
                Text(notice).font(.meta).foregroundStyle(.secondary).accessibilityIdentifier("about.notice")
            }
        }
    }

    private func save() {
        if store.importAboutYou(pasted) {
            pasted = ""
            replacing = false
            notice = nil
        } else {
            notice = String(localized: "That looks too short. Paste the whole answer.")
        }
    }

    // MARK: Imported

    private func summary(_ about: AboutYou) -> some View {
        let sections = about.sections
        return VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text("Koe knows you a little better.")
                    .font(.question)
                    .accessibilityAddTraits(.isHeader)
                Text("Imported \(about.importedAt.formatted(date: .abbreviated, time: .shortened)).")
                    .font(.notes)
                    .foregroundStyle(.secondary)
            }
            if let plan = store.importPlan, !plan.isEmpty {
                setUpCard(plan)
            }
            if sections.isEmpty {
                Text(about.text)
                    .font(.footnote)
                    .lineLimit(8)
                    .accessibilityIdentifier("about.text")
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(sections, id: \.heading) { section in
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            Text(section.heading.label).font(.subheadline.weight(.semibold))
                            Text(section.text)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(4)
                        }
                        .padding(.vertical, Theme.Spacing.m)
                        .accessibilityElement(children: .combine)
                        Divider()
                    }
                }
                .accessibilityIdentifier("about.sections")
            }
            HStack(spacing: Theme.Spacing.m) {
                Button("Redo it") { replacing = true }
                    .inkButton()
                    .accessibilityIdentifier("about.redo")
                Button("Forget it", role: .destructive) { store.removeAboutYou() }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("about.remove")
            }
            .controlSize(.large)
        }
    }
}

// MARK: Set up Koe

extension AboutYouSheet {
    /// "Koe will set up:" the direction and first moves the import gives, and the button that writes
    /// them. Before onboarding it's the way in; after, it updates the plan.
    func setUpCard(_ plan: ResetFlow.ImportPlan) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text("Koe will set up")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                // Older replies have no "becoming" part; then identity repeats the vision, so show it once.
                if plan.direction.identity != plan.direction.vision {
                    planRow("Who you're becoming", plan.direction.identity)
                }
                planRow("The life you want", plan.direction.vision)
                planRow("The life you refuse", plan.direction.antiVision)
                planRow("This year", plan.direction.yearGoal)
                planRow("This month", plan.direction.currentFocus)
            }
            if !plan.moves.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text("Koe checks on").font(.subheadline.weight(.semibold))
                    ForEach(plan.moves, id: \.title) { move in
                        Label {
                            Text("\(move.title) · \(move.schedule.label.lowercasedFirstLetter) at \(move.checkInTime)")
                        } icon: {
                            Image(systemName: "square")
                        }
                        .font(.footnote)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Button {
                store.setUpFromImport()
                dismiss()
            } label: {
                Text(store.state.hasStarted ? "Update Koe with this" : "Set up Koe with this").frame(maxWidth: .infinity)
            }
            .inkButton()
            .controlSize(.large)
            .accessibilityIdentifier("about.setUp")
        }
        .padding(Theme.Spacing.l)
        .background(Theme.Colors.card, in: .rect(cornerRadius: Theme.Radius.card))
    }

    @ViewBuilder
    private func planRow(_ title: LocalizedStringKey, _ value: String) -> some View {
        if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(value).font(.footnote).foregroundStyle(.secondary).lineLimit(3)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

private extension String {
    var lowercasedFirstLetter: String {
        guard let first else { return self }
        return first.lowercased() + dropFirst()
    }
}

#Preview("Not imported") {
    AboutYouSheet(store: .seeded(LifeState()))
}

#Preview("Imported, dark, large text") {
    AboutYouSheet(store: .seeded(LifeState(aboutYou: AboutYou(text: Samples.aboutYou, importedAt: .now))))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}
