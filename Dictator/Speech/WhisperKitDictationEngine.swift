import AVFoundation
import DictatorParakeet
import Foundation
import Observation
import WhisperKit

/// Owns the warm in-memory WhisperKit instance for low-latency live dictation on release.
private actor WhisperKitDictationSession {
    private var whisper: WhisperKit?
    private var loadedVariant: WhisperModelVariant?
    private var loadedModelPath: String?

    var currentVariant: WhisperModelVariant? { loadedVariant }

    func warmUp(variant: WhisperModelVariant, modelPath: String) async throws {
        if loadedVariant == variant, loadedModelPath == modelPath, whisper != nil {
            return
        }
        await unload()
        let config = WhisperKitConfig(
            model: variant.rawValue,
            modelFolder: modelPath,
            verbose: false,
            logLevel: .error,
            download: false
        )
        let instance = try await WhisperKit(config)
        whisper = instance
        loadedVariant = variant
        loadedModelPath = modelPath
    }

    func unload() async {
        await whisper?.unloadModels()
        whisper = nil
        loadedVariant = nil
        loadedModelPath = nil
    }

    func transcribe(
        samples: [Float],
        variant: WhisperModelVariant,
        modelPath: String,
        languageCode: String?,
        vocabularyHints: [String],
        builtInHints: [String]
    ) async throws -> (text: String, processingSeconds: Double) {
        let prepared = WhisperKitDecodingSupport.prepareAudio(samples)
        guard prepared.hasSpeech, !prepared.samples.isEmpty else {
            return ("", 0)
        }

        try await warmUp(variant: variant, modelPath: modelPath)
        guard let whisper else { throw CocoaError(.fileReadUnknown) }

        let promptTokens = whisper.tokenizer.flatMap { tokenizer in
            WhisperKitDecodingSupport.conditioningPromptTokens(
                customAndContextHints: vocabularyHints,
                builtInHints: builtInHints,
                languageCode: languageCode,
                tokenizer: tokenizer
            )
        }
        let options = WhisperKitDecodingSupport.decodingOptions(
            languageCode: languageCode,
            sampleCount: prepared.samples.count,
            tokenizer: whisper.tokenizer,
            promptTokens: promptTokens,
            isFileTranscription: false
        )

        let started = ContinuousClock.now
        let results = try await whisper.transcribe(audioArray: prepared.samples, decodeOptions: options)
        let elapsed = ContinuousClock.now - started
        let processingSeconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        let joined = results
            .map(\.text)
            .joined(separator: " ")
        let sanitized = WhisperKitDecodingSupport.sanitizeTranscript(
            joined,
            speechActiveRatio: prepared.speechActiveRatio,
            rms: prepared.rms,
            audioSeconds: prepared.audioSeconds,
            promptWords: vocabularyHints
        )
        return (sanitized, processingSeconds)
    }
}

/// Manages warm-up, idle memory release, and live-dictation transcription with WhisperKit.
@MainActor @Observable
final class WhisperKitDictationEngine {
    private(set) var isWarmingUp = false
    private(set) var activeTranscriptions = 0
    private(set) var loadedVariant: WhisperModelVariant?
    private(set) var lastRun: (audioSeconds: Double, processingSeconds: Double)?
    private(set) var lastError: String?

    @ObservationIgnored private let session = WhisperKitDictationSession()
    @ObservationIgnored private var warmUpTask: Task<Bool, Never>?
    @ObservationIgnored private var warmUpKey: String?
    @ObservationIgnored private var idleUnloadTask: Task<Void, Never>?
    private static let idleUnloadInterval: Duration = .seconds(600)

    var isTranscribing: Bool { activeTranscriptions > 0 }
    var isBusy: Bool { isWarmingUp || isTranscribing }

    nonisolated static func languageCode(for localeIdentifier: String) -> String? {
        let trimmed = localeIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.lowercased() != "auto" else { return nil }
        let code = Locale(identifier: trimmed).language.languageCode?.identifier
            ?? trimmed.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init)
        guard let code = code?.lowercased(), !code.isEmpty else { return nil }
        return code
    }

    @discardableResult
    func warmUp(variant: WhisperModelVariant, modelPath: String) -> Task<Bool, Never> {
        let key = "\(variant.rawValue)|\(modelPath)"
        if let warmUpTask, warmUpKey == key { return warmUpTask }
        warmUpTask?.cancel()
        idleUnloadTask?.cancel()
        isWarmingUp = true
        lastError = nil
        warmUpKey = key
        let task = Task { @MainActor [weak self] in
            guard let self else { return false }
            defer {
                self.isWarmingUp = false
                self.warmUpTask = nil
                self.warmUpKey = nil
            }
            do {
                try await self.session.warmUp(variant: variant, modelPath: modelPath)
                self.loadedVariant = variant
                self.scheduleIdleUnload()
                return true
            } catch {
                self.lastError = error.localizedDescription
                self.loadedVariant = nil
                return false
            }
        }
        warmUpTask = task
        return task
    }

    func unload() {
        idleUnloadTask?.cancel()
        idleUnloadTask = nil
        warmUpTask?.cancel()
        warmUpTask = nil
        warmUpKey = nil
        loadedVariant = nil
        Task { await session.unload() }
    }

    func transcribe(
        _ buffers: [AVAudioPCMBuffer],
        variant: WhisperModelVariant,
        modelPath: String,
        localeIdentifier: String,
        vocabularyHints: [String] = [],
        builtInHints: [String] = []
    ) async throws -> String {
        idleUnloadTask?.cancel()
        activeTranscriptions += 1
        defer {
            activeTranscriptions = max(0, activeTranscriptions - 1)
            scheduleIdleUnload()
        }
        let samples = try ParakeetRecognizer.samples(from: buffers)
        guard !samples.isEmpty else { throw ParakeetRecognizerError.noAudio }

        let result = try await session.transcribe(
            samples: samples,
            variant: variant,
            modelPath: modelPath,
            languageCode: Self.languageCode(for: localeIdentifier),
            vocabularyHints: vocabularyHints,
            builtInHints: builtInHints
        )
        loadedVariant = variant
        lastError = nil
        let audioSeconds = Double(samples.count) / Double(ParakeetRecognizer.sampleRate)
        lastRun = (audioSeconds: audioSeconds, processingSeconds: result.processingSeconds)
        return result.text
    }

    private func scheduleIdleUnload() {
        idleUnloadTask?.cancel()
        guard !isBusy, loadedVariant != nil else { return }
        idleUnloadTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.idleUnloadInterval)
            guard let self, !Task.isCancelled, !self.isBusy else { return }
            self.unload()
        }
    }
}
