import Foundation
import Observation
import WhisperKit
import AVFoundation

struct WhisperKitLanguage: Identifiable, Hashable {
    let identifier: String
    let name: String
    var id: String { identifier }

    static let options = [
        WhisperKitLanguage(identifier: "", name: "Auto-detect"),
        WhisperKitLanguage(identifier: "en", name: "English"),
        WhisperKitLanguage(identifier: "ar", name: "Arabic"),
        WhisperKitLanguage(identifier: "zh", name: "Chinese"),
        WhisperKitLanguage(identifier: "nl", name: "Dutch"),
        WhisperKitLanguage(identifier: "fr", name: "French"),
        WhisperKitLanguage(identifier: "de", name: "German"),
        WhisperKitLanguage(identifier: "hi", name: "Hindi"),
        WhisperKitLanguage(identifier: "it", name: "Italian"),
        WhisperKitLanguage(identifier: "ja", name: "Japanese"),
        WhisperKitLanguage(identifier: "ko", name: "Korean"),
        WhisperKitLanguage(identifier: "pt", name: "Portuguese"),
        WhisperKitLanguage(identifier: "ru", name: "Russian"),
        WhisperKitLanguage(identifier: "es", name: "Spanish")
    ]
}

enum WhisperModelVariant: String, CaseIterable, Identifiable {
    case largeTurbo = "large-v3-v20240930_626MB"
    case distilLargeV3 = "distil-large-v3_594MB"
    case largeV3 = "large-v3_947MB"
    case small
    case base
    case tiny

    var id: String { rawValue }
    var title: String {
        switch self {
        case .largeTurbo: "Large v3 Turbo · best multilingual (~626 MB)"
        case .distilLargeV3: "Distil Large v3 · fast English (~594 MB)"
        case .largeV3: "Large v3 · maximum accuracy (~947 MB)"
        case .small: "Small · balanced (~244 MB)"
        case .base: "Base · lighter (~142 MB)"
        case .tiny: "Tiny · fastest, lower accuracy"
        }
    }
}

@MainActor @Observable
final class WhisperKitFileTranscriber {
    private(set) var isDownloading = false
    private(set) var isTranscribing = false
    private(set) var downloadProgress: Double = 0
    private(set) var downloadCompletedBytes: Int64 = 0
    private(set) var downloadTotalBytes: Int64 = 0
    private(set) var text = ""
    private(set) var cues: [SubtitleCue] = []
    private(set) var status: String?
    private(set) var error: String?
    @ObservationIgnored private var downloadTask: Task<Void, Never>?
    @ObservationIgnored private var transcriptionTask: Task<Void, Never>?
    @ObservationIgnored var onSessionUpdate: ((FileTranscriptionSession) -> Void)?
    @ObservationIgnored var onModelDownloaded: ((WhisperModelVariant, String) -> Void)?
    @ObservationIgnored private(set) var activeSessionID = UUID()
    @ObservationIgnored private var activeSourceName: String?
    @ObservationIgnored private var activeLanguageIdentifier = ""
    @ObservationIgnored private var activeModelVariant: String?
    private(set) var downloadedModels: [String: String] = UserDefaults.standard.dictionary(forKey: "whisperKitModelPaths") as? [String: String] ?? [:] {
        didSet { UserDefaults.standard.set(downloadedModels, forKey: "whisperKitModelPaths") }
    }
    var selectedVariant = WhisperModelVariant(
        rawValue: UserDefaults.standard.string(forKey: "whisperKitModel") ?? WhisperModelVariant.largeTurbo.rawValue
    ) ?? .largeTurbo {
        didSet { UserDefaults.standard.set(selectedVariant.rawValue, forKey: "whisperKitModel") }
    }
    var selectedLanguage = UserDefaults.standard.string(forKey: "whisperKitLanguage") ?? "" {
        didSet { UserDefaults.standard.set(selectedLanguage, forKey: "whisperKitLanguage") }
    }

    var downloadProgressDescription: String {
        let completed = ByteCountFormatter.string(fromByteCount: downloadCompletedBytes, countStyle: .file)
        if downloadTotalBytes > 0 {
            let total = ByteCountFormatter.string(fromByteCount: downloadTotalBytes, countStyle: .file)
            return "\(completed) of \(total) · \(Int(downloadProgress * 100))%"
        }
        return "\(completed) downloaded · \(Int(downloadProgress * 100))%"
    }

    var selectedModelPath: String? {
        guard let path = downloadedModels[selectedVariant.rawValue],
              FileManager.default.fileExists(atPath: path) else { return nil }
        return path
    }

    var selectedModelIsDownloaded: Bool {
        selectedModelPath != nil
    }

    private static var modelRoot: URL {
        let directory = AppDataDirectory.url.appending(path: "WhisperKitModels", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private static func modelRoot(for variant: WhisperModelVariant) -> URL {
        let directory = modelRoot.appending(path: variant.rawValue, directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    func downloadSelectedModel() {
        guard !isDownloading, !selectedModelIsDownloaded else { return }
        isDownloading = true
        downloadProgress = 0
        downloadCompletedBytes = 0
        downloadTotalBytes = 0
        status = "Downloading \(selectedVariant.rawValue) from Hugging Face…"
        error = nil
        let variant = selectedVariant
        downloadTask = Task { [weak self] in await self?.performDownload(variant) }
    }

    func cancelDownload() {
        guard isDownloading else { return }
        status = "Cancelling model download…"
        downloadTask?.cancel()
    }

    private func performDownload(_ variant: WhisperModelVariant) async {
        do {
            let folder = try await WhisperKit.download(
                variant: variant.rawValue,
                downloadBase: Self.modelRoot(for: variant),
                useBackgroundSession: true,
                progressCallback: { [weak self] progress in
                    Task { @MainActor [weak self] in
                        self?.downloadProgress = progress.fractionCompleted
                        self?.downloadCompletedBytes = progress.completedUnitCount
                        self?.downloadTotalBytes = max(0, progress.totalUnitCount)
                    }
                })
            try Task.checkCancellation()
            downloadedModels[variant.rawValue] = folder.path
            status = "\(variant.rawValue) is downloaded and stored on this Mac."
            onModelDownloaded?(variant, folder.path)
        } catch is CancellationError {
            try? FileManager.default.removeItem(at: Self.modelRoot(for: variant))
            status = "Model download cancelled."
        } catch {
            if Task.isCancelled {
                try? FileManager.default.removeItem(at: Self.modelRoot(for: variant))
                status = "Model download cancelled."
            } else {
                self.error = "Model download failed: \(error.localizedDescription)"
                status = nil
            }
        }
        isDownloading = false
        downloadTask = nil
    }

    func removeSelectedModel() {
        guard !isDownloading, !isTranscribing, downloadedModels[selectedVariant.rawValue] != nil else { return }
        do {
            try FileManager.default.removeItem(at: Self.modelRoot(for: selectedVariant))
            downloadedModels[selectedVariant.rawValue] = nil
            status = "Removed \(selectedVariant.rawValue) from this Mac."
            error = nil
        } catch {
            self.error = "Model removal failed: \(error.localizedDescription)"
        }
    }

    func replaceText(_ value: String) {
        guard !isTranscribing else { return }
        text = value
    }

    func restore(_ session: FileTranscriptionSession) {
        guard !isTranscribing, !isDownloading else { return }
        text = session.text
        cues = session.cues
        activeSessionID = session.id
        activeSourceName = session.sourceName
        activeLanguageIdentifier = session.languageIdentifier
        activeModelVariant = session.modelVariant
        selectedLanguage = session.languageIdentifier
        if let variant = session.modelVariant, let parsedVariant = WhisperModelVariant(rawValue: variant) {
            selectedVariant = parsedVariant
        }
        status = "Restored from this Mac. Original audio was not copied."
        error = nil
    }

    func clear() {
        guard !isTranscribing else { return }
        text = ""
        cues = []
        activeSourceName = nil
        activeSessionID = UUID()
        status = nil
        error = nil
    }

    func transcribe(file url: URL, languageIdentifier: String, vocabularyHints: [String] = [], sessionID: UUID = UUID()) {
        guard !isTranscribing, !isDownloading else { return }
        guard selectedModelIsDownloaded,
              let modelPath = downloadedModels[selectedVariant.rawValue] else {
            error = "Download the selected model before using WhisperKit."
            return
        }
        isTranscribing = true
        activeSessionID = sessionID
        activeSourceName = url.lastPathComponent
        activeLanguageIdentifier = languageIdentifier
        activeModelVariant = selectedVariant.rawValue
        status = "Loading the local model…"
        error = nil
        text = ""
        cues = []
        let variant = selectedVariant
        transcriptionTask = Task { [weak self] in
            await self?.performTranscription(file: url, modelPath: modelPath,
                                             variant: variant, languageIdentifier: languageIdentifier,
                                             vocabularyHints: vocabularyHints)
        }
    }

    func cancelTranscription() {
        guard isTranscribing else { return }
        status = "Cancelling transcription…"
        transcriptionTask?.cancel()
    }

    private func performTranscription(file url: URL, modelPath: String,
                                      variant: WhisperModelVariant, languageIdentifier: String,
                                      vocabularyHints: [String]) async {
        var whisper: WhisperKit?
        do {
            try Task.checkCancellation()
            let sourceDuration = try? await AVURLAsset(url: url).load(.duration)
            try Task.checkCancellation()
            let config = WhisperKitConfig(model: variant.rawValue, modelFolder: modelPath,
                                          verbose: false, logLevel: .error, download: false)
            whisper = try await WhisperKit(config)
            try Task.checkCancellation()
            status = "Transcribing locally…"
            guard let whisper else { throw CocoaError(.fileReadUnknown) }
            let languageCode = WhisperKitDictationEngine.languageCode(for: languageIdentifier)
            let promptTokens = whisper.tokenizer.flatMap { tokenizer in
                WhisperKitDecodingSupport.conditioningPromptTokens(
                    customAndContextHints: vocabularyHints,
                    builtInHints: DictationContextHints.builtInWords,
                    languageCode: languageCode,
                    tokenizer: tokenizer
                )
            }
            let estimatedSampleCount = Int((sourceDuration?.seconds ?? 60) * Double(WhisperKit.sampleRate))
            let options = WhisperKitDecodingSupport.decodingOptions(
                languageCode: languageCode,
                sampleCount: estimatedSampleCount,
                tokenizer: whisper.tokenizer,
                promptTokens: promptTokens,
                isFileTranscription: true
            )
            let results = try await whisper.transcribe(
                audioPath: url.path,
                audioInputOptions: AudioInputOptions(audioLoadingMode: .incremental),
                decodeOptions: options,
                callback: { _ in !Task.isCancelled })
            try Task.checkCancellation()
            let rawText = results.map(\.text).joined(separator: " ")
            let cleanedText = WhisperKitDecodingSupport.sanitizeTranscript(
                rawText,
                speechActiveRatio: 1.0,
                rms: 0.1,
                audioSeconds: sourceDuration?.seconds ?? 60,
                promptWords: vocabularyHints
            )
            let snapperTerms = vocabularyHints + DictationContextHints.builtInWords
            text = DictationVocabularySnapper.apply(cleanedText, terms: snapperTerms)
            let decodedCues: [SubtitleCue] = results.flatMap(\.segments).compactMap { segment in
                let segmentText = WhisperKitDecodingSupport.sanitizeTranscript(
                    segment.text,
                    speechActiveRatio: 1.0,
                    rms: 0.1,
                    audioSeconds: TimeInterval(max(0, segment.end - segment.start)),
                    promptWords: vocabularyHints
                )
                let snappedSegment = DictationVocabularySnapper.apply(segmentText, terms: snapperTerms)
                guard !snappedSegment.isEmpty else { return nil }
                return SubtitleCue(
                    start: TimeInterval(segment.start),
                    duration: TimeInterval(max(0, segment.end - segment.start)),
                    text: snappedSegment
                )
            }
            cues = SubtitleCueLimiter.clamp(decodedCues, to: sourceDuration?.seconds)
            status = text.isEmpty ? "No speech was detected in this file." : "Finished locally. The source audio was not changed."
        } catch {
            if Task.isCancelled || error is CancellationError {
                status = "Transcription cancelled."
            } else {
                self.error = "WhisperKit transcription failed: \(error.localizedDescription)"
                status = nil
            }
        }
        await whisper?.unloadModels()
        isTranscribing = false
        transcriptionTask = nil
        persistActiveSessionIfNeeded()
    }

    private func persistActiveSessionIfNeeded() {
        guard let activeSourceName, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        onSessionUpdate?(FileTranscriptionSession(
            id: activeSessionID,
            sourceName: activeSourceName,
            engine: .whisperKit,
            languageIdentifier: activeLanguageIdentifier,
            modelVariant: activeModelVariant,
            text: text,
            cues: cues))
    }
}
