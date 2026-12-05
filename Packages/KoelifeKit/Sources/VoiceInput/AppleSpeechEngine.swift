@preconcurrency import AVFoundation
import Foundation
import os
import Speech

// `@preconcurrency import AVFoundation`: AVAudioPCMBuffer and AVAudioConverter aren't annotated
// Sendable yet; buffers only cross from the audio thread into the analyzer's input stream.

/// On-device transcription with SpeechAnalyzer + SpeechTranscriber (iOS 26).
/// Audio goes from the mic straight into the analyzer and is never written to disk or sent anywhere.
public actor AppleSpeechEngine: SpeechEngine {
    private let locale: Locale
    private var audioEngine: AVAudioEngine?
    private var analyzer: SpeechAnalyzer?
    private var inputs: AsyncStream<AnalyzerInput>.Continuation?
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
        if let audioEngine {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        audioEngine = nil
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

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let engine = AVAudioEngine()
        let micFormat = engine.inputNode.outputFormat(forBus: 0)
        let tap = AudioTap(from: micFormat, to: format, inputs: inputs, events: events)
        engine.inputNode.installTap(onBus: 0, bufferSize: 4096, format: micFormat, block: Self.tapBlock(tap))
        engine.prepare()
        try engine.start()
        audioEngine = engine

        try await analyzer.start(inputSequence: inputSequence)
        for try await result in transcriber.results {
            let text = String(result.text.characters)
            events.yield(result.isFinal ? .final(text) : .partial(text))
        }
        events.finish()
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
