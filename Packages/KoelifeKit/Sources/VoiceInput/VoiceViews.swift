import DesignSystem
import SwiftUI
import UIKit

/// "Talk instead" under any text field: the words land in the field as you speak.
/// Tap again to stop. Hidden when the app has no dictation wired in.
public struct DictateButton: View {
    @Binding private var text: String
    private let id: String
    @Environment(\.dictation) private var dictation
    @State private var before: String?

    public init(text: Binding<String>, id: String) {
        _text = text
        self.id = id
    }

    private var isMine: Bool {
        dictation?.owner == id && dictation?.isActive == true
    }

    public var body: some View {
        if let dictation {
            Button {
                if isMine {
                    let prefix = before
                    Task {
                        // The last words can land in the same update that ends listening, after
                        // `isMine` is already false, so apply the final transcript here too.
                        // A superseded stop returns nil: the words already streamed in stay.
                        if let final = await dictation.stop(), let prefix {
                            text = Dictation.join(prefix, final)
                        }
                    }
                } else {
                    before = text
                    dictation.start(owner: id)
                }
            } label: {
                HStack(spacing: Theme.Spacing.s) {
                    if isMine {
                        LevelBars(level: dictation.level).frame(width: 22, height: 16)
                        Text("Listening, tap to stop")
                    } else {
                        Image(systemName: "mic.fill")
                        Text("Talk instead")
                    }
                }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, Theme.Spacing.m)
                .padding(.vertical, Theme.Spacing.s)
                .foregroundStyle(isMine ? Theme.Colors.onAccent : Theme.Colors.accent)
                .background(isMine ? Theme.Colors.accent : Theme.Colors.well, in: .capsule)
            }
            .buttonStyle(.plain)
            .disabled(dictation.isActive && !isMine)
            .accessibilityIdentifier("\(id).dictate")
            .accessibilityLabel(isMine ? Text("Stop dictation") : Text("Talk instead of typing"))
            .onChange(of: dictation.transcript) { _, spoken in
                guard dictation.owner == id, let before else { return }
                text = Dictation.join(before, spoken)
            }
            .onChange(of: dictation.isActive) { _, active in
                guard !active else { return }
                if dictation.owner == id, let before, !dictation.transcript.isEmpty {
                    text = Dictation.join(before, dictation.transcript)
                }
                before = nil
            }
            .onDisappear {
                if isMine {
                    dictation.cancel()
                }
            }
            .animation(.snappy, value: isMine)
            if case .denied = dictation.phase, dictation.owner == id {
                MicDeniedNote()
            }
        }
    }
}

/// Five bars that follow the microphone level.
public struct LevelBars: View {
    private let level: Double
    public init(level: Double) {
        self.level = level
    }

    public var body: some View {
        GeometryReader { geometry in
            HStack(alignment: .center, spacing: geometry.size.width * 0.1) {
                ForEach(0 ..< 5, id: \.self) { index in
                    let shape: [Double] = [0.4, 0.7, 1, 0.7, 0.4]
                    Capsule()
                        .frame(height: max(3, geometry.size.height * (0.25 + 0.75 * level) * shape[index]))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(.snappy(duration: 0.12), value: level)
        .accessibilityHidden(true)
    }
}

/// Shown when the mic or speech permission was turned down.
public struct MicDeniedNote: View {
    @Environment(\.openURL) private var openURL
    public init() {}

    public var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Text("Koelife needs the microphone to hear you. Nothing is recorded or sent.")
                .font(.meta)
                .foregroundStyle(.secondary)
            Button("Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
            .font(.meta.weight(.semibold))
        }
    }
}
