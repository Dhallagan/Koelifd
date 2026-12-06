@preconcurrency import AVFoundation
import Foundation
import os
import Speech
import UIKit

// `@preconcurrency import AVFoundation`: AVAudioPCMBuffer and AVAudioConverter aren't annotated
// Sendable yet; buffers only cross from the audio thread into the analyzer's input stream.

/// On-device transcription with SpeechAnalyzer + SpeechTranscriber (iOS 26).
/// Audio goes from the mic straight into the analyzer and is never written to disk or sent anywhere.
///
/// Listening survives leaving the app (the app declares the `audio` background mode) and
/// restarts the mic after a call, Siri, or a headphone change, which stop it without asking.
public actor AppleSpeechEngine: SpeechEngine {
    private let locale: Locale
    private var audioEngine: AVAudioEngine?
    private var analyzer: SpeechAnalyzer?
    private var inputs: AsyncStream<AnalyzerInput>.Continuation?
    private var events: AsyncThrowingStream<SpeechEvent, Error>.Continuation?
    /// The format the analyzer was prepared for; a restarted mic converts to it again.
    private var analyzerFormat: AVAudioFormat?
    /// Interruption, route and foreground observers, removed by `stop()`.
    private var observers: [NSObjectProtocol] = []
    /// Set by `stop()`. Startup checks it before touching the mic, so a stop that lands while
    /// assets install or the analyzer prepares ends the session instead of being lost.
    private var stopRequested = false
    private let logger = Logger(subsystem: "app.koelife", category: "voice")

    public init(locale: Locale = .current) {
        self.locale = locale
    }

    public func authorize() async -> Bool {
        stopRequested = false
        let microphone = await AVAudioApplication.requestRecordPermission()
        let speech = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        return microphone && speech
    }

    nonisolated public func events() -> AsyncThrowingStream<SpeechEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.run(continuation)
                } catch {
                    // Release the mic, analyzer and audio session before reporting the failure,
                    // so "Try again" starts from a clean engine.
                    await self.stop()
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public func stop() async {
        stopRequested = true
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers = []
        if let audioEngine {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        audioEngine = nil
        events = nil
        analyzerFormat = nil
        inputs?.finish()
        inputs = nil
        do {
            try await analyzer?.finalizeAndFinishThroughEndOfInput()
        } catch {
            logger.error("Finalize failed: \(error.localizedDescription, privacy: .public)")
        }
        analyzer = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func run(_ events: AsyncThrowingStream<SpeechEvent, Error>.Continuation) async throws {
        guard let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) else {
            throw VoiceError.unsupportedLanguage
        }
        let transcriber = SpeechTranscriber(
            locale: supported,
            transcriptionOptions: [],
            reportingOptions: [.volatileResults],
            attributeOptions: []
        )
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw VoiceError.noAudioFormat
        }
        try await analyzer.prepareToAnalyze(in: format)
        // No awaits from here until the engine is running, so a stop can't slip in between.
        guard !stopRequested else {
            events.finish()
            return
        }
        let (inputSequence, inputs) = AsyncStream<AnalyzerInput>.makeStream()
        self.analyzer = analyzer
        self.inputs = inputs
        self.events = events
        analyzerFormat = format

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let engine = AVAudioEngine()
        audioEngine = engine
        try startMic(engine)
        await observeInterruptions(of: engine)

        try await analyzer.start(inputSequence: inputSequence)
        for try await result in transcriber.results {
            let text = String(result.text.characters)
            events.yield(result.isFinal ? .final(text) : .partial(text))
        }
        events.finish()
    }

    /// (Re)installs the tap for the mic's current format and starts the engine. The analyzer's input
    /// stream stays open across restarts, so a gap in audio just becomes a pause in the transcript.
    private func startMic(_ engine: AVAudioEngine) throws {
        guard let inputs, let events, let analyzerFormat else { return }
        engine.inputNode.removeTap(onBus: 0)
        let micFormat = engine.inputNode.outputFormat(forBus: 0)
        guard micFormat.sampleRate > 0, micFormat.channelCount > 0 else { throw VoiceError.noAudioFormat }
        let tap = AudioTap(from: micFormat, to: analyzerFormat, inputs: inputs, events: events)
        engine.inputNode.installTap(onBus: 0, bufferSize: 4096, format: micFormat, block: Self.tapBlock(tap))
        engine.prepare()
        try engine.start()
    }

    /// A call or Siri (interruption), new headphones (configuration change), or coming back to the
    /// app all can leave the mic stopped. Each one restarts it if we are still listening.
    private func observeInterruptions(of engine: AVAudioEngine) async {
        // Read on the main actor in case UIKit's SDK isolates the constant there.
        let becameActive = await MainActor.run { UIApplication.didBecomeActiveNotification }
        guard !stopRequested else { return }
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { [weak self] note in
                let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                guard raw == AVAudioSession.InterruptionType.ended.rawValue else { return }
                Task { await self?.resumeMic(reason: "interruption ended") }
            },
            center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
                Task { await self?.resumeMic(reason: "audio route changed") }
            },
            center.addObserver(forName: becameActive, object: nil, queue: nil) { [weak self] _ in
                Task { await self?.resumeMic(reason: "app became active") }
            },
        ]
    }

    private func resumeMic(reason: String) {
        guard !stopRequested, let audioEngine, !audioEngine.isRunning else { return }
        logger.info("Restarting the mic: \(reason, privacy: .public)")
        do {
            try AVAudioSession.sharedInstance().setActive(true, options: .notifyOthersOnDeactivation)
            try startMic(audioEngine)
        } catch {
            // Another app may still hold the mic; the next interruption end or return to the app retries.
            logger.error("Mic restart failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Built outside the actor so the block isn't actor-isolated: it runs on the audio thread.
    nonisolated private static func tapBlock(_ tap: AudioTap) -> AVAudioNodeTapBlock {
        { buffer, _ in tap.handle(buffer) }
    }
}

/// Converts mic buffers to the analyzer's format and reports the level.
/// Only ever touched from the audio thread after init, so it is safe to send there.
private final class AudioTap: @unchecked Sendable {
    private let converter: AVAudioConverter?
    private let target: AVAudioFormat
    private let inputs: AsyncStream<AnalyzerInput>.Continuation
    private let events: AsyncThrowingStream<SpeechEvent, Error>.Continuation
    private var lastLevel = Date.distantPast

    init(
        from source: AVAudioFormat,
        to target: AVAudioFormat,
        inputs: AsyncStream<AnalyzerInput>.Continuation,
        events: AsyncThrowingStream<SpeechEvent, Error>.Continuation
    ) {
        converter = source == target ? nil : AVAudioConverter(from: source, to: target)
        self.target = target
        self.inputs = inputs
        self.events = events
    }

    func handle(_ buffer: AVAudioPCMBuffer) {
        reportLevel(buffer)
        guard let converter else {
            inputs.yield(AnalyzerInput(buffer: buffer))
            return
        }
        let ratio = target.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1
        guard let converted = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
        let fed = Flag()
        var error: NSError?
        converter.convert(to: converted, error: &error) { _, status in
            if fed.value {
                status.pointee = .noDataNow
                return nil
            }
            fed.value = true
            status.pointee = .haveData
            return buffer
        }
        if error == nil {
            inputs.yield(AnalyzerInput(buffer: converted))
        }
    }

    /// RMS of the first channel mapped from -50...0 dB to 0...1, at most 20 times a second.
    private func reportLevel(_ buffer: AVAudioPCMBuffer) {
        let now = Date()
        guard now.timeIntervalSince(lastLevel) > 0.05, let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
        lastLevel = now
        var sum: Float = 0
        for index in 0 ..< Int(buffer.frameLength) {
            sum += samples[index] * samples[index]
        }
        let rms = sqrt(sum / Float(buffer.frameLength))
        let decibels = 20 * log10(max(rms, 0.000_01))
        events.yield(.level(Double(min(max((decibels + 50) / 50, 0), 1))))
    }

    private final class Flag: @unchecked Sendable {
        var value = false
    }
}
