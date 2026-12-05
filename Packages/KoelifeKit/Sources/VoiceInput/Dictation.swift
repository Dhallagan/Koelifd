import Foundation
import Observation
import SwiftUI

/// What a speech engine reports while you talk.
public enum SpeechEvent: Sendable, Equatable {
    /// In-flight words that may still change.
    case partial(String)
    /// Settled words; appended to the transcript.
    case final(String)
    /// Microphone level, 0...1.
    case level(Double)
}

public enum VoiceError: LocalizedError, Sendable {
    case unsupportedLanguage
    case noAudioFormat

    public var errorDescription: String? {
        switch self {
        case .unsupportedLanguage: String(localized: "Voice isn't available in your language yet.")
        case .noAudioFormat: String(localized: "Couldn't start the microphone.")
        }
    }
}

/// On-device speech to text. The app wires `AppleSpeechEngine`; previews and UI tests use `ScriptedSpeechEngine`.
public protocol SpeechEngine: Sendable {
    /// Asks for microphone and speech permission. False when either is denied.
    func authorize() async -> Bool
    /// Starts listening. The stream ends after `stop()` once the last words are settled.
    func events() -> AsyncThrowingStream<SpeechEvent, Error>
    func stop() async
}

/// One dictation at a time, shared by the brain dump and every field that takes voice.
/// Audio never leaves the phone and is never stored; only the transcript is kept, by the caller.
@MainActor
@Observable
public final class Dictation {
    public enum Phase: Equatable, Sendable {
        case idle, starting, listening, denied
        case failed(String)
    }

    public private(set) var phase: Phase = .idle
    public private(set) var settled = ""
    public private(set) var pending = ""
    public private(set) var level: Double = 0
    public private(set) var startedAt: Date?
    /// Who started the current dictation, so only that field follows the words.
    public private(set) var owner: String?

    public var transcript: String {
        Self.join(settled, pending)
    }

    public var isActive: Bool {
        phase == .starting || phase == .listening
    }

    private let engine: any SpeechEngine
    @ObservationIgnored private var task: Task<Void, Never>?
    /// Bumped by every start and cancel; a task only writes state while it is the current session.
    @ObservationIgnored private var session = 0
    /// The last cancel's engine shutdown, which the next start waits for.
    @ObservationIgnored private var teardown: Task<Void, Never>?

    public init(engine: any SpeechEngine) {
        self.engine = engine
    }

    public func start(owner: String) {
        guard !isActive else { return }
        self.owner = owner
        settled = ""
        pending = ""
        level = 0
        phase = .starting
        session += 1
        let mine = session
        let teardown = teardown
        task = Task { [engine] in
            // A cancelled session's engine.stop() must finish before this one starts the mic,
            // and nothing an old session does afterwards may touch this one's state.
            await teardown?.value
            guard await engine.authorize() else {
                end(mine, as: .denied)
                return
            }
            guard session == mine else { return }
            phase = .listening
            startedAt = .now
            do {
                for try await event in engine.events() where session == mine {
                    handle(event)
                }
                end(mine, as: .idle, onlyIfListening: true)
            } catch is CancellationError {
                end(mine, as: .idle)
            } catch {
                end(mine, as: .failed(error.localizedDescription))
            }
        }
    }

    private func handle(_ event: SpeechEvent) {
        switch event {
        case let .partial(text): pending = text
        case let .final(text):
            settled = Self.join(settled, text)
            pending = ""
        case let .level(value): level = value
        }
    }

    /// Settles the phase, but only for the session that is still current.
    private func end(_ mine: Int, as final: Phase, onlyIfListening: Bool = false) {
        guard session == mine else { return }
        if !onlyIfListening || phase == .listening {
            phase = final
        }
        level = 0
    }

    /// Stops listening, waits for the last words to settle, and returns the whole transcript, or
    /// nil when this session was cancelled meanwhile (callers then keep what they already have).
    @discardableResult
    public func stop() async -> String? {
        // Capture this session: if it is cancelled and another one starts while the last words
        // settle, this stop must neither read nor change the new session's transcript.
        let mine = session
        let running = task
        await engine.stop()
        await running?.value
        guard session == mine else { return nil }
        if pending.isEmpty == false {
            settled = Self.join(settled, pending)
            pending = ""
        }
        phase = .idle
        level = 0
        return settled
    }

    public func cancel() {
        task?.cancel()
        session += 1
        let previous = teardown
        teardown = Task { [engine] in
            await previous?.value
            await engine.stop()
        }
        phase = .idle
        settled = ""
        pending = ""
        level = 0
        owner = nil
    }

    /// Whole seconds since listening started.
    public func elapsed(at now: Date) -> Int {
        guard let startedAt else { return 0 }
        return max(0, Int(now.timeIntervalSince(startedAt)))
    }

    static func join(_ lhs: String, _ rhs: String) -> String {
        let left = lhs.trimmingCharacters(in: .whitespaces)
        let right = rhs.trimmingCharacters(in: .whitespaces)
        if left.isEmpty {
            return right
        }
        if right.isEmpty {
            return left
        }
        return left + " " + right
    }
}

public extension EnvironmentValues {
    /// Nil hides every voice control (for example in previews that don't care).
    @Entry var dictation: Dictation? = nil // swiftlint:disable:this implicit_optional_initialization
}

/// Speaks a fixed script word by word: previews, UI tests and the simulator without a mic.
public struct ScriptedSpeechEngine: SpeechEngine {
    private let script: String
    private let wordDelay: Duration
    private let stopper = Stopper()

    public init(script: String = Self.sample, wordDelay: Duration = .milliseconds(140)) {
        self.script = script
        self.wordDelay = wordDelay
    }

    public static let sample = """
    Okay so I need to call mom tomorrow. I'm stressed about money right now. \
    Apply to Stripe by Friday, and write every morning at 7. I keep scrolling at night and I hate it.
    """

    public func authorize() async -> Bool {
        true
    }

    public func events() -> AsyncThrowingStream<SpeechEvent, Error> {
        let sentences = script.split(separator: ".", omittingEmptySubsequences: true).map { $0 + "." }
        return AsyncThrowingStream { continuation in
            let task = Task {
                await stopper.reset()
                for sentence in sentences {
                    var words: [Substring] = []
                    for word in sentence.split(separator: " ") {
                        if await stopper.isStopped {
                            break
                        }
                        words.append(word)
                        continuation.yield(.partial(words.joined(separator: " ")))
                        continuation.yield(.level(Double.random(in: 0.3 ... 0.9)))
                        try? await Task.sleep(for: wordDelay)
                    }
                    continuation.yield(.final(words.joined(separator: " ")))
                    if await stopper.isStopped {
                        break
                    }
                }
                await stopper.waitUntilStopped()
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public func stop() async {
        await stopper.stop()
    }

    private actor Stopper {
        private(set) var isStopped = false
        private var waiters: [CheckedContinuation<Void, Never>] = []

        func reset() {
            isStopped = false
        }

        func stop() {
            isStopped = true
            waiters.forEach { $0.resume() }
            waiters.removeAll()
        }

        func waitUntilStopped() async {
            if isStopped {
                return
            }
            await withCheckedContinuation { waiters.append($0) }
        }
    }
}
