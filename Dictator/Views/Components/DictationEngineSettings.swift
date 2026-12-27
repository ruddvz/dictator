import DictatorParakeet
import SwiftUI

/// Settings rows for choosing the dictation engine and setting up Parakeet: size, download
/// progress, warm-up, language and the last dictation's timing.
struct DictationEngineRows: View {
    @Environment(AppModel.self) private var model
    @State private var confirmRemoveModel = false

    var body: some View {
        @Bindable var model = model
        @Bindable var parakeet = model.parakeet

        SettingsRow(title: "Speech engine", detail: engineDetail) {
            MenuPicker(selection: $model.dictationEngine,
                       options: DictationEngine.allCases.map { ($0, $0.title) })
        }
        if model.dictationEngine == .whisperKit {
            whisperKitRows
        }
        if model.dictationEngine == .parakeet {
            SettingsRow(title: "Parakeet model", detail: modelDetail,
                        detailTint: needsAttention ? Theme.danger : Theme.ink2) {
                HStack(spacing: Theme.s2) {
                    Text(parakeet.model.title)
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                        .accessibilityLabel("Selected model: \(parakeet.model.title)")
                    // Before a download, the download is this row's own control, not a row of its own.
                    if needsDownload {
                        Button(downloadTitle) { parakeet.download() }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                }
                .fixedSize()
            }
            if !needsDownload {
                GroupRow {
                    if parakeet.phase == .downloading {
                        HStack(spacing: Theme.s3) {
                            ProgressView(value: parakeet.downloadFraction)
                                .tint(Theme.signal)
                                .accessibilityLabel("Downloading the Parakeet model")
                            Text("\(Int(parakeet.downloadFraction * 100))%")
                                .font(.hkMeta.monospacedDigit())
                                .foregroundStyle(Theme.ink2)
                            Button("Cancel") { parakeet.cancelDownload() }
                                .buttonStyle(SecondaryButtonStyle())
                        }
                    } else if parakeet.phase == .warmingUp {
                        HStack(spacing: Theme.s3) {
                            ProgressView()
                                .controlSize(.small)
                                .accessibilityLabel("Warming up Parakeet")
                            Text("First load compiles for the Neural Engine and can take a minute.")
                                .font(.hkCaption)
                                .foregroundStyle(Theme.ink2)
                        }
                    } else {
                        HStack(spacing: Theme.s2) {
                            if parakeet.isTranscribing {
                                ProgressView()
                                    .controlSize(.small)
                                    .accessibilityLabel("Transcribing with Parakeet")
                            }
                            if parakeet.phase != .ready {
                                Button("Load now") { parakeet.warmUp() }
                                    .buttonStyle(PrimaryButtonStyle())
                            }
                            Button("Remove model") { confirmRemoveModel = true }
                                .buttonStyle(SecondaryButtonStyle())
                                .disabled(parakeet.isBusy || model.audio.isRunning || model.isFinalizingDictation)
                                .confirmationDialog("Remove the Parakeet model?", isPresented: $confirmRemoveModel,
                                                    titleVisibility: .visible) {
                                    Button("Remove model", role: .destructive) { parakeet.removeModel() }
                                    Button("Cancel", role: .cancel) {}
                                } message: {
                                    Text("English dictation will use Apple Speech until you download Parakeet again.")
                                }
                        }
                    }
                }
            }
        }
    }

    /// Not downloaded and not mid-download or warm-up: the row offers the download itself.
    private var needsDownload: Bool {
        let parakeet = model.parakeet
        return !parakeet.isDownloaded && parakeet.phase != .downloading && parakeet.phase != .warmingUp
    }

    private var engineDetail: String {
        switch model.dictationEngine {
        case .appleSpeech:
            "Built into macOS. No download, and words appear as you speak."
        case .parakeet:
            "Parakeet Unified runs locally on this Mac. Dictation is English-only and the final text arrives when you let go."
        case .whisperKit:
            "WhisperKit runs locally on this Mac. Strongest accuracy on accents, multilingual speech, and technical names."
        }
    }

    @ViewBuilder
    private var whisperKitRows: some View {
        @Bindable var whisper = model.whisperFileTranscriber
        let whisperEngine = model.whisperDictation
        let isBusy = whisper.isDownloading || whisper.isTranscribing || whisperEngine.isBusy
            || model.audio.isRunning || model.isFinalizingDictation

        SettingsRow(title: "WhisperKit model",
                    detail: whisperDetail,
                    detailTint: whisper.error != nil || whisperEngine.lastError != nil ? Theme.danger : Theme.ink2) {
            HStack(spacing: Theme.s2) {
                MenuPicker(selection: $whisper.selectedVariant,
                           options: WhisperModelVariant.allCases.map { ($0, $0.title) })
                    .disabled(isBusy)
                if !whisper.selectedModelIsDownloaded && !whisper.isDownloading {
                    Button("Download") { whisper.downloadSelectedModel() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(isBusy)
                }
            }
        }
        if whisper.isDownloading || whisperEngine.isWarmingUp || whisper.selectedModelIsDownloaded {
            GroupRow {
                if whisper.isDownloading {
                    HStack(spacing: Theme.s3) {
                        ProgressView(value: whisper.downloadProgress)
                            .tint(Theme.signal)
                            .accessibilityLabel("Downloading WhisperKit model")
                        Text(whisper.downloadProgressDescription)
                            .font(.hkCaption.monospacedDigit())
                            .foregroundStyle(Theme.ink2)
                        Button("Cancel") { whisper.cancelDownload() }
                            .buttonStyle(SecondaryButtonStyle())
                            .disabled(whisper.status == "Cancelling model download…")
                    }
                } else if whisperEngine.isWarmingUp {
                    HStack(spacing: Theme.s3) {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel("Warming up WhisperKit")
                        Text("Loading WhisperKit on this Mac…")
                            .font(.hkCaption)
                            .foregroundStyle(Theme.ink2)
                    }
                } else {
                    HStack(spacing: Theme.s2) {
                        if whisperEngine.isTranscribing {
                            ProgressView()
                                .controlSize(.small)
                                .accessibilityLabel("Transcribing with WhisperKit")
                        }
                        if whisperEngine.loadedVariant != whisper.selectedVariant,
                           let modelPath = whisper.selectedModelPath {
                            Button("Load now") { whisperEngine.warmUp(variant: whisper.selectedVariant, modelPath: modelPath) }
                                .buttonStyle(PrimaryButtonStyle())
                                .disabled(isBusy)
                        }
                        Button("Remove model") { confirmRemoveModel = true }
                            .buttonStyle(SecondaryButtonStyle())
                            .disabled(isBusy)
                            .confirmationDialog("Remove \(whisper.selectedVariant.rawValue) WhisperKit model?",
                                                isPresented: $confirmRemoveModel,
                                                titleVisibility: .visible) {
                                Button("Remove model", role: .destructive) {
                                    whisperEngine.unload()
                                    whisper.removeSelectedModel()
                                }
                                Button("Cancel", role: .cancel) {}
                            } message: {
                                Text("Dictation will fall back until you download a model again. Files and Dictation share this model.")
                            }
                    }
                }
            }
        }
    }

    private var whisperDetail: String {
        let whisper = model.whisperFileTranscriber
        let engine = model.whisperDictation
        if let err = whisper.error ?? engine.lastError { return err }
        if whisper.isDownloading { return whisper.status ?? "Downloading model…" }
        if !whisper.selectedModelIsDownloaded {
            return "Shared with Files. Pick Large v3 Turbo or Distil Large v3 for best accuracy."
        }
        var line = "Downloaded (\(whisper.selectedVariant.rawValue)) on this Mac."
        if let lastRun = engine.lastRun {
            line += String(format: " · last dictation %.2f s for %.1f s of audio",
                           lastRun.processingSeconds, lastRun.audioSeconds)
        } else if engine.loadedVariant == whisper.selectedVariant {
            line += " Ready offline."
        }
        return line
    }

    private var modelDetail: String {
        let parakeet = model.parakeet
        if !parakeet.model.supports(localeIdentifier: model.dictationLanguage) {
            let language = DictationLanguage.named(model.dictationLanguage).name
            return "Parakeet Unified is configured for English. \(language) dictation uses Apple Speech."
        }
        return parakeet.statusDescription
    }

    private var needsAttention: Bool {
        if case .failed = model.parakeet.phase { return true }
        return false
    }

    private var downloadTitle: String {
        if case .failed = model.parakeet.phase { return "Try again" }
        return "Download"
    }
}
