import DesignSystem
import LifeKit
import SwiftUI
import VoiceInput

/// Talk instead of type: everything on your mind, in one go. Koe sorts it into to-dos
/// (with Undo) and echoes back what wasn't one. Opens listening; one big button to finish.
struct BrainDumpView: View {
    let store: LifeStore
    let dictation: Dictation
    @Environment(\.dismiss) private var dismiss
    @State private var finishing = false

    private static let prompts: [LocalizedStringKey] = [
        "What did you tell someone you'd do?",
        "What's due this week?",
        "What keeps slipping?",
        "What's on your mind that isn't a to-do?",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                        if dictation.transcript.isEmpty {
                            promptList
                        } else {
                            transcript
                        }
                        Color.clear.frame(height: 1).id("end")
                    }
                    .padding(.horizontal, Theme.Spacing.xl)
                    .padding(.top, Theme.Spacing.xl)
                }
                .onChange(of: dictation.transcript) { proxy.scrollTo("end", anchor: .bottom) }
            }
            if case .denied = dictation.phase {
                MicDeniedNote().padding(.horizontal, Theme.Spacing.xl)
            } else if case let .failed(message) = dictation.phase {
                InlineBanner(message, actionTitle: "Try again") { dictation.start(owner: "braindump") }
                    .padding(.horizontal, Theme.Spacing.xl)
            }
            finishBar
        }
        .background(Theme.Colors.ground)
        .onAppear { dictation.start(owner: "braindump") }
        .interactiveDismissDisabled(!dictation.transcript.isEmpty)
        .sensoryFeedback(.start, trigger: dictation.phase == .listening)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.m) {
            StatusTile(dictation.phase == .listening ? .listening : .waiting(until: .now), size: 44)
            VStack(alignment: .leading, spacing: 1) {
                Text("Brain dump").font(.headline)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(subtitle(at: context.date)).font(.meta).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            Spacer()
            Button("Cancel") {
                dictation.cancel()
                dismiss()
            }
            .accessibilityIdentifier("braindump.cancel")
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.top, Theme.Spacing.xl)
    }

    private func subtitle(at date: Date) -> String {
        switch dictation.phase {
        case .starting: return String(localized: "Getting the mic ready")
        case .listening:
            let seconds = dictation.elapsed(at: date)
            return String(localized: "Listening · \(seconds / 60):\(String(format: "%02d", seconds % 60))")
        default: return String(localized: "Say it all. Koe sorts it.")
        }
    }

    private var promptList: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text("Say everything. Don't organize it.").font(.question)
            Text(
                "Koe turns what you'll do into to-dos and keeps the rest as notes. Nothing is recorded; only the words stay on this iPhone."
            )
            .font(.notes)
            .foregroundStyle(.secondary)
            ListHeading("If you're stuck")
            ForEach(Array(Self.prompts.enumerated()), id: \.offset) { _, prompt in
                Text(prompt).font(.row).foregroundStyle(.secondary)
            }
        }
    }

    /// Settled words in ink, words still forming in gray.
    private var transcript: some View {
        Text(
            "\(Text(verbatim: dictation.settled))\(Text(verbatim: dictation.pending.isEmpty ? "" : " " + dictation.pending).foregroundStyle(.secondary))"
        )
        .font(.title3)
        .lineSpacing(4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
        .accessibilityIdentifier("braindump.transcript")
    }

    private var finishBar: some View {
        VStack(spacing: Theme.Spacing.s) {
            Button(action: finish) {
                ZStack {
                    Circle()
                        .stroke(Theme.Colors.accent.opacity(0.18), lineWidth: 10)
                        .scaleEffect(1 + dictation.level * 0.35)
                    Circle().fill(Theme.Colors.accent)
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Theme.Colors.onAccent)
                        .frame(width: 24, height: 24)
                }
                .frame(width: 76, height: 76)
                .animation(.snappy(duration: 0.12), value: dictation.level)
            }
            .buttonStyle(.plain)
            .disabled(finishing || dictation.phase == .starting)
            .accessibilityLabel("Done, sort it")
            .accessibilityIdentifier("braindump.done")
            Text(finishing ? "Sorting…" : "Done").font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.xl)
    }

    private func finish() {
        finishing = true
        let seconds = dictation.elapsed(at: .now)
        Task {
            let text = await dictation.stop()
            dismiss()
            if let text {
                await store.brainDump(text, seconds: seconds)
            }
        }
    }
}

#Preview("Brain dump, scripted") {
    BrainDumpView(store: .preview(), dictation: Dictation(engine: ScriptedSpeechEngine()))
}
