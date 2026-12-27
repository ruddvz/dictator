import XCTest
@testable import Dictator

final class WhisperKitDecodingSupportTests: XCTestCase {
    func testNonSpeechTokensExcludeWhitespaceAndSpecialTokens() {
        var table: [String: Int] = [
            " ": 220,
            ",": 11,
            ".": 13,
            "?": 30,
            "!": 0,
            "'": 6,
            "-": 12,
        ]
        var nextID = 1_000
        for symbol in WhisperKitDecodingSupport.nonSpeechSingleSymbols + WhisperKitDecodingSupport.nonSpeechMultiSymbols {
            table[symbol] = nextID
            nextID += 1
            table[" " + symbol] = nextID
            nextID += 1
        }
        table["「"] = 50_300 // special-range token should be ignored
        table[" 「"] = 220   // whitespace token must never be suppressed

        let suppressed = WhisperKitDecodingSupport.nonSpeechTokens(
            encode: { text in table[text].map { [$0] } ?? [] },
            specialTokenBegin: 50_257,
            whitespaceToken: 220
        )

        XCTAssertFalse(suppressed.contains(220))
        XCTAssertFalse(suppressed.contains(11))
        XCTAssertFalse(suppressed.contains(13))
        XCTAssertFalse(suppressed.contains(30))
        XCTAssertFalse(suppressed.contains(0))
        XCTAssertFalse(suppressed.contains(6))
        XCTAssertFalse(suppressed.contains(12))
        XCTAssertFalse(suppressed.contains(50_300))
        XCTAssertTrue(suppressed.contains(table["["]!))
        XCTAssertTrue(suppressed.contains(table[" ["]!))
        XCTAssertTrue(suppressed.contains(table["♪♪"]!))
    }

    func testConditioningPromptTokensPrioritizeUserTermsAndOmitVocabularyLabel() {
        var encodedPrompt = ""
        let englishTokens = WhisperKitDecodingSupport.conditioningPromptTokens(
            customAndContextHints: ["Vadodara", "Curvv", "vadodara"],
            builtInHints: ["Dictator", "Claude"],
            languageCode: "en",
            encode: { text in
                encodedPrompt = text
                return Array(1...text.count)
            },
            specialTokenBegin: 50_257
        )
        XCTAssertNotNil(englishTokens)
        XCTAssertEqual(encodedPrompt, "Vadodara, Curvv, Dictator, Claude.")
        XCTAssertFalse(encodedPrompt.contains("Vocabulary:"))

        var hindiPrompt = ""
        _ = WhisperKitDecodingSupport.conditioningPromptTokens(
            customAndContextHints: ["Vadodara"],
            builtInHints: ["Dictator", "Claude"],
            languageCode: "hi",
            encode: { text in
                hindiPrompt = text
                return [10, 20]
            },
            specialTokenBegin: 50_257
        )
        XCTAssertEqual(hindiPrompt, "Vadodara.")
    }

    func testDecodingOptionsFixShortClipsAndEnableLongVADChunking() {
        let shortOptions = WhisperKitDecodingSupport.decodingOptions(
            languageCode: nil,
            sampleCount: 9_600,
            tokenizer: nil,
            promptTokens: [1, 2],
            isFileTranscription: false
        )
        XCTAssertEqual(shortOptions.windowClipTime, 0.0)
        XCTAssertNil(shortOptions.chunkingStrategy)
        XCTAssertTrue(shortOptions.detectLanguage)
        XCTAssertTrue(shortOptions.suppressBlank)
        XCTAssertFalse(shortOptions.withoutTimestamps)
        XCTAssertEqual(shortOptions.compressionRatioThreshold, 2.4)
        XCTAssertEqual(shortOptions.logProbThreshold, -1.0)
        XCTAssertEqual(shortOptions.noSpeechThreshold, 0.6)
        XCTAssertEqual(shortOptions.promptTokens, [1, 2])

        let longOptions = WhisperKitDecodingSupport.decodingOptions(
            languageCode: "en",
            sampleCount: 45 * 16_000,
            tokenizer: nil,
            promptTokens: nil,
            isFileTranscription: false
        )
        XCTAssertEqual(longOptions.windowClipTime, 1.0)
        XCTAssertEqual(longOptions.chunkingStrategy, .vad)
        XCTAssertFalse(longOptions.detectLanguage)
    }

    func testPrepareAudioSkipsDeadSilenceAndTrimsTrailingSilence() {
        let deadSilence = [Float](repeating: 0.0002, count: 16_000)
        let silentPrepared = WhisperKitDecodingSupport.prepareAudio(deadSilence, sampleRate: 16_000)
        XCTAssertFalse(silentPrepared.hasSpeech)
        XCTAssertTrue(silentPrepared.samples.isEmpty)

        // 2s silence + 0.5s quiet speech (0.025 peak) + 2s trailing silence
        var samples = [Float](repeating: 0, count: 4 * 16_000 + 8_000)
        for i in (2 * 16_000)..<(2 * 16_000 + 8_000) {
            samples[i] = 0.025 * sin(Float(i) * 0.1)
        }
        let prepared = WhisperKitDecodingSupport.prepareAudio(samples, sampleRate: 16_000)
        XCTAssertTrue(prepared.hasSpeech)
        XCTAssertLessThan(prepared.samples.count, samples.count)
        let maxAbs = prepared.samples.map { abs($0) }.max() ?? 0
        XCTAssertGreaterThan(maxAbs, 0.1)
    }

    func testSanitizeTranscriptStripsArtifactsAndLowEnergyHallucinations() {
        XCTAssertEqual(
            WhisperKitDecodingSupport.sanitizeTranscript(
                "[MUSIC] Hello world [BLANK_AUDIO]",
                speechActiveRatio: 0.6,
                rms: 0.05,
                audioSeconds: 2.0
            ),
            "Hello world"
        )
        XCTAssertEqual(
            WhisperKitDecodingSupport.sanitizeTranscript(
                "Thanks for watching.",
                speechActiveRatio: 0.05,
                rms: 0.004,
                audioSeconds: 1.5
            ),
            ""
        )
        XCTAssertEqual(
            WhisperKitDecodingSupport.sanitizeTranscript(
                "Bye.",
                speechActiveRatio: 0.02,
                rms: 0.002,
                audioSeconds: 1.0
            ),
            ""
        )
        XCTAssertEqual(
            WhisperKitDecodingSupport.sanitizeTranscript(
                "Bye.",
                speechActiveRatio: 0.5,
                rms: 0.05,
                audioSeconds: 0.8
            ),
            "Bye."
        )
    }

    func testPhoneticVocabularySnapperFixesCommonMisrecognitionsSafely() {
        XCTAssertEqual(
            DictationVocabularySnapper.apply("the curve EV", terms: ["Curvv"]),
            "the Curvv EV"
        )
        XCTAssertEqual(
            DictationVocabularySnapper.apply("Open Clod now", terms: ["Claude"]),
            "Open Claude now"
        )
        XCTAssertEqual(
            DictationVocabularySnapper.apply("a clod of dirt", terms: ["Claude"]),
            "a clod of dirt"
        )
        XCTAssertEqual(
            DictationVocabularySnapper.apply("Use chat g p t today", terms: ["ChatGPT"]),
            "Use ChatGPT today"
        )
        XCTAssertEqual(
            DictationVocabularySnapper.apply("Deploy on super base", terms: ["Supabase"]),
            "Deploy on Supabase"
        )
        XCTAssertEqual(
            DictationVocabularySnapper.apply("Use Claude code with Whisper kit", terms: DictationContextHints.builtInWords),
            "Use Claude Code with WhisperKit"
        )
    }

    func testWhisperVariantsAndAutoDetectLanguageSupport() {
        XCTAssertTrue(WhisperModelVariant.allCases.contains(.largeTurbo))
        XCTAssertTrue(WhisperModelVariant.allCases.contains(.distilLargeV3))
        XCTAssertTrue(WhisperModelVariant.allCases.contains(.largeV3))
        XCTAssertEqual(DictationLanguage.named("auto"), .autoDetect)
        XCTAssertTrue(DictationLanguage.isSupported("auto"))
        let fallbackApple = DictationLanguage.resolvedAppleLocale(for: "auto")
        XCTAssertNotEqual(fallbackApple.lowercased(), "auto")
        XCTAssertFalse(fallbackApple.isEmpty)
    }
}
