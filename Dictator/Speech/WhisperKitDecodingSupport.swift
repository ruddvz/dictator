import DictatorParakeet
import Foundation
import WhisperKit

/// Shared OpenAI Whisper decoding configuration, non-speech token suppression,
/// voice-activity silence trimming, and hallucination filtering for WhisperKit.
enum WhisperKitDecodingSupport {
    struct PreparedAudio: Equatable {
        let samples: [Float]
        let hasSpeech: Bool
        let speechActiveRatio: Float
        let rms: Float
        let peak: Float
        let audioSeconds: Double
    }

    /// Exact non-speech symbol set from `openai/whisper` (`whisper/tokenizer.py`).
    /// Keeps standard prose punctuation (`,`, `.`, `?`, `!`, `'`, `-`) intact while
    /// blocking stage directions, music notes, and speaker brackets (`[MUSIC]`, `(applause)`, `♪♪`).
    static let nonSpeechSingleSymbols: [String] = Array(
        "\"#()*+/:;<=>@[\\]^_`{|}~「」『』"
    ).map(String.init)

    static let nonSpeechMultiSymbols: [String] = [
        "<<", ">>", "<<<", ">>>", "--", "---", "-(", "-[", "('", "(\"",
        "((", "))", "(((", ")))", "[[", "]]", "{{", "}}", "♪♪", "♪♪♪"
    ]

    /// Classic Whisper silence/end-of-video hallucinations emitted when `noSpeechProb` is unavailable.
    private static let strictSilenceHallucinations: Set<String> = [
        "thanks for watching",
        "thank you for watching",
        "thanks for listening",
        "thank you for listening",
        "please subscribe",
        "like and subscribe",
        "subscribe to my channel",
        "subtitles by",
        "translated by",
        "amara org",
        "mbc 뉴스"
    ]

    /// Words that are plausible real short commands when spoken clearly, but common Whisper
    /// hallucinations on near-silent mic taps.
    private static let lowEnergyHallucinations: Set<String> = [
        "you", "bye", "bye bye", "thank you", "thanks", "subscribe"
    ]

    private static let artifactTagRegex = try! NSRegularExpression(
        pattern: #"(?i)\[(?:blank_audio|music|applause|laughter|inaudible|silence|noise|cough|sigh|cheering)\]|\((?:music|applause|laughter|inaudible|silence|noise|foreign)\)"#
    )

    static func nonSpeechTokens(using tokenizer: WhisperTokenizer) -> [Int] {
        nonSpeechTokens(
            encode: { tokenizer.encode(text: $0) },
            specialTokenBegin: tokenizer.specialTokens.specialTokenBegin,
            whitespaceToken: tokenizer.specialTokens.whitespaceToken
        )
    }

    static func nonSpeechTokens(
        encode: (String) -> [Int],
        specialTokenBegin: Int,
        whitespaceToken: Int
    ) -> [Int] {
        var suppressed = Set<Int>()
        for symbol in nonSpeechSingleSymbols + nonSpeechMultiSymbols {
            for candidate in [symbol, " " + symbol] {
                let ids = encode(candidate)
                if let first = ids.first,
                   first != whitespaceToken,
                   first >= 0,
                   first < specialTokenBegin {
                    suppressed.insert(first)
                }
            }
        }
        return suppressed.sorted()
    }

    /// Builds conditioning `promptTokens` using OpenAI Whisper's prior-transcript style
    /// (never a `"Vocabulary:"` label that short clips can echo back), prioritizing user
    /// vocabulary and active context ahead of generic built-in tech terms.
    static func conditioningPromptTokens(
        customAndContextHints: [String],
        builtInHints: [String],
        languageCode: String?,
        tokenizer: WhisperTokenizer
    ) -> [Int]? {
        conditioningPromptTokens(
            customAndContextHints: customAndContextHints,
            builtInHints: builtInHints,
            languageCode: languageCode,
            encode: { tokenizer.encode(text: $0) },
            specialTokenBegin: tokenizer.specialTokens.specialTokenBegin
        )
    }

    static func conditioningPromptTokens(
        customAndContextHints: [String],
        builtInHints: [String],
        languageCode: String?,
        encode: (String) -> [Int],
        specialTokenBegin: Int
    ) -> [Int]? {
        let includeBuiltIns = languageCode == nil || languageCode?.lowercased() == "en"
        let combined = includeBuiltIns ? customAndContextHints + builtInHints : customAndContextHints
        var seen = Set<String>()
        var ordered: [String] = []
        for raw in combined {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.folding(options: [.caseInsensitive, .diacriticInsensitive],
                                      locale: Locale(identifier: "en_US_POSIX"))
            guard seen.insert(key).inserted else { continue }
            ordered.append(trimmed)
            if ordered.count == 40 { break }
        }
        guard !ordered.isEmpty else { return nil }

        let prompt = ordered.joined(separator: ", ") + "."
        let encoded = encode(prompt).filter { $0 >= 0 && $0 < specialTokenBegin }
        guard !encoded.isEmpty else { return nil }
        return Array(encoded.prefix(160))
    }

    /// Computes speech energy, trims excessive leading/trailing dead air while keeping natural
    /// padding, and gently boosts whispered speech so Whisper doesn't hallucinate on silence.
    static func prepareAudio(_ samples: [Float], sampleRate: Int = WhisperKit.sampleRate) -> PreparedAudio {
        guard !samples.isEmpty, sampleRate > 0 else {
            return PreparedAudio(samples: [], hasSpeech: false, speechActiveRatio: 0, rms: 0, peak: 0, audioSeconds: 0)
        }

        var peak: Float = 0
        var sumSquares: Double = 0
        for sample in samples {
            let mag = abs(sample)
            if mag > peak { peak = mag }
            sumSquares += Double(sample) * Double(sample)
        }
        let rms = Float(sqrt(sumSquares / Double(samples.count)))
        let audioSeconds = Double(samples.count) / Double(sampleRate)

        let frameSize = max(1, sampleRate / 20) // 50ms frames
        var activeFrames: [Bool] = []
        activeFrames.reserveCapacity((samples.count + frameSize - 1) / frameSize)

        var index = 0
        while index < samples.count {
            let end = min(samples.count, index + frameSize)
            var framePeak: Float = 0
            var frameSumSq: Double = 0
            for i in index..<end {
                let s = samples[i]
                let mag = abs(s)
                if mag > framePeak { framePeak = mag }
                frameSumSq += Double(s) * Double(s)
            }
            let frameRMS = Float(sqrt(frameSumSq / Double(end - index)))
            activeFrames.append(frameRMS >= 0.004 || framePeak >= 0.014)
            index = end
        }

        let activeCount = activeFrames.filter { $0 }.count
        let speechActiveRatio = activeFrames.isEmpty ? 0 : Float(activeCount) / Float(activeFrames.count)

        guard activeCount > 0 || peak >= 0.012 || rms >= 0.003 else {
            return PreparedAudio(
                samples: [],
                hasSpeech: false,
                speechActiveRatio: speechActiveRatio,
                rms: rms,
                peak: peak,
                audioSeconds: audioSeconds
            )
        }

        let trimmed: [Float]
        if let firstActive = activeFrames.firstIndex(where: { $0 }),
           let lastActive = activeFrames.lastIndex(where: { $0 }) {
            let prePadSamples = Int(Double(sampleRate) * 0.35)
            let postPadSamples = Int(Double(sampleRate) * 0.40)
            let startSample = max(0, firstActive * frameSize - prePadSamples)
            let endSample = min(samples.count, (lastActive + 1) * frameSize + postPadSamples)
            trimmed = Array(samples[startSample..<endSample])
        } else {
            trimmed = samples
        }

        let normalized = ParakeetRecognizer.normalizeQuietSpeech(trimmed)
        return PreparedAudio(
            samples: normalized,
            hasSpeech: true,
            speechActiveRatio: speechActiveRatio,
            rms: rms,
            peak: peak,
            audioSeconds: audioSeconds
        )
    }

    static func decodingOptions(
        languageCode: String?,
        sampleCount: Int,
        tokenizer: WhisperTokenizer?,
        promptTokens: [Int]?,
        isFileTranscription: Bool
    ) -> DecodingOptions {
        let isLongAudio = isFileTranscription || sampleCount > 30 * WhisperKit.sampleRate
        return DecodingOptions(
            task: .transcribe,
            language: languageCode,
            temperature: 0.0,
            temperatureIncrementOnFallback: 0.2,
            temperatureFallbackCount: 5,
            usePrefillPrompt: true,
            detectLanguage: languageCode == nil,
            skipSpecialTokens: true,
            withoutTimestamps: false,
            // WhisperKit defaults windowClipTime to 1.0s, which drops <1s short commands completely.
            windowClipTime: isLongAudio ? 1.0 : 0.0,
            promptTokens: promptTokens,
            suppressBlank: true,
            suppressTokens: tokenizer.map { nonSpeechTokens(using: $0) } ?? [],
            compressionRatioThreshold: 2.4,
            logProbThreshold: -1.0,
            firstTokenLogProbThreshold: -1.5,
            noSpeechThreshold: 0.6,
            chunkingStrategy: isLongAudio ? .vad : nil
        )
    }

    /// Removes stray non-speech annotations and filters known Whisper silence hallucinations.
    static func sanitizeTranscript(
        _ raw: String,
        speechActiveRatio: Float,
        rms: Float,
        audioSeconds: Double,
        promptWords: [String] = []
    ) -> String {
        var cleaned = artifactTagRegex.stringByReplacingMatches(
            in: raw,
            range: NSRange(raw.startIndex..., in: raw),
            withTemplate: " "
        )
        cleaned = cleaned
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return "" }

        let normalized = cleaned
            .lowercased()
            .trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines))
            .replacingOccurrences(of: #"[.,!?;:]+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if strictSilenceHallucinations.contains(normalized) && (speechActiveRatio < 0.25 || audioSeconds < 2.5) {
            return ""
        }
        if lowEnergyHallucinations.contains(normalized) && speechActiveRatio < 0.08 && rms < 0.008 {
            return ""
        }

        // If Whisper echoed back the conditioning prompt verbatim on low-speech audio, drop it.
        if !promptWords.isEmpty, speechActiveRatio < 0.15 {
            let promptNormalized = promptWords.prefix(40).joined(separator: " ")
                .lowercased()
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            if normalized == promptNormalized {
                return ""
            }
        }

        return cleaned
    }
}
