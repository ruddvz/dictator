import CoreAudio
import Foundation
import XCTest
@testable import Dictator

@MainActor
final class TypeWhisperParityTests: XCTestCase {
    func testPreferredMicrophoneOrderResolvesFirstConnectedMatch() {
        let builtIn = AudioDevices.Device(id: AudioDeviceID(10), name: "MacBook Pro Microphone")
        let airPods = AudioDevices.Device(id: AudioDeviceID(20), name: "AirPods Pro")
        let usb = AudioDevices.Device(id: AudioDeviceID(30), name: "Shure MV7")

        XCTAssertEqual(
            AudioService.resolvedDeviceID(selected: AudioDeviceID(10),
                                          preferredNames: ["Shure MV7"],
                                          in: [builtIn, airPods, usb]),
            AudioDeviceID(10)
        )
        XCTAssertEqual(
            AudioService.resolvedDeviceID(selected: nil,
                                          preferredNames: ["Yeti Nano", "shure mv7", "AirPods Pro"],
                                          in: [builtIn, airPods, usb]),
            AudioDeviceID(30)
        )
        XCTAssertNil(
            AudioService.resolvedDeviceID(selected: nil,
                                          preferredNames: ["Disconnected Mic"],
                                          in: [builtIn, airPods])
        )
    }

    func testAudioDuckingModeDisplayTitles() {
        XCTAssertEqual(AudioDuckingMode.mute.rawValue, "Mute completely")
        XCTAssertEqual(AudioDuckingMode.duck.rawValue, "Lower to 15%")
    }

    func testFileTranscriptionWorkspacePreventsRestoreWhileQueueRuns() {
        let workspace = FileTranscriptionWorkspace()
        XCTAssertTrue(workspace.shouldRestoreLatest(isBusy: false))

        workspace.isQueueRunning = true
        XCTAssertFalse(workspace.shouldRestoreLatest(isBusy: false))
    }

    func testBatchFileQueueEnqueueRemoveAndClearCompleted() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DictatorBatchQueueTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let fileA = tmpDir.appendingPathComponent("a.m4a")
        let fileB = tmpDir.appendingPathComponent("b.m4a")
        let subDir = tmpDir.appendingPathComponent("folder", isDirectory: true)
        try Data("a".utf8).write(to: fileA)
        try Data("b".utf8).write(to: fileB)
        try FileManager.default.createDirectory(at: subDir, withIntermediateDirectories: true)

        let model = AppModel()
        model.enqueueFileTranscriptions([fileA, fileA, subDir, fileB], autoStart: false)

        XCTAssertEqual(model.fileTranscriptionWorkspace.queue.map(\.fileName), ["a.m4a", "b.m4a"])

        let activeID = model.fileTranscriptionWorkspace.queue[0].id
        let doneID = model.fileTranscriptionWorkspace.queue[1].id
        model.fileTranscriptionWorkspace.queue[0].status = .transcribing
        model.fileTranscriptionWorkspace.queue[1].status = .completed(sessionID: UUID())

        model.removeFileQueueItem(activeID)
        XCTAssertEqual(model.fileTranscriptionWorkspace.queue.count, 2)

        model.clearCompletedFileQueue()
        XCTAssertEqual(model.fileTranscriptionWorkspace.queue.map(\.id), [activeID])

        model.fileTranscriptionWorkspace.queue[0].status = .failed("boom")
        model.removeFileQueueItem(activeID)
        XCTAssertTrue(model.fileTranscriptionWorkspace.queue.isEmpty)
        _ = doneID
    }

    func testMeetingSpeakerFormatterDetectsAndRenamesExactLabels() {
        let transcript = """
        Speaker 1: Welcome everyone.
        Speaker 10: Can you hear me?
        **Speaker 2**: Yes, loud and clear.
        speaker 1 mentioned Speaker 1 earlier.
        """

        XCTAssertEqual(
            MeetingSpeakerFormatter.detectedSpeakers(in: transcript),
            ["Speaker 1", "Speaker 10", "Speaker 2"]
        )

        let renamed = MeetingSpeakerFormatter.renameSpeaker(in: transcript, from: "Speaker 1:", to: "Sarah:")
        XCTAssertEqual(
            renamed,
            """
            Sarah: Welcome everyone.
            Speaker 10: Can you hear me?
            **Speaker 2**: Yes, loud and clear.
            speaker 1 mentioned Speaker 1 earlier.
            """
        )
    }

    func testMeetingSpeakerFormatterFormatsTurnsAndIsIdempotent() {
        let raw = "Hello team.\n\nHi Sarah, ready when you are."
        let formatted = MeetingSpeakerFormatter.formatSpeakerTurns(in: raw)
        XCTAssertEqual(formatted, "Speaker 1: Hello team.\n\nSpeaker 2: Hi Sarah, ready when you are.")
        XCTAssertEqual(MeetingSpeakerFormatter.formatSpeakerTurns(in: formatted), formatted)
    }

    func testParakeetFileVocabularyExcludesUnrequestedBuiltInBrands() {
        let model = AppModel()
        let vocab = model.fileTranscriptionVocabulary
        let expectedUserTerms = Set(DictationVocabulary.terms(from: model.dictationTerms).map { $0.lowercased() })
        if !expectedUserTerms.contains("chatgpt") {
            XCTAssertFalse(vocab.contains(where: { $0.caseInsensitiveCompare("ChatGPT") == .orderedSame }))
        }
    }

    func testWhisperKitDictationLanguageCodeAndEnumCases() {
        XCTAssertEqual(DictationEngine.allCases, [.appleSpeech, .parakeet, .whisperKit])
        XCTAssertEqual(WhisperKitDictationEngine.languageCode(for: "en-IN"), "en")
        XCTAssertEqual(WhisperKitDictationEngine.languageCode(for: "hi-IN"), "hi")
        XCTAssertNil(WhisperKitDictationEngine.languageCode(for: ""))
        XCTAssertNil(WhisperKitDictationEngine.languageCode(for: "auto"))
    }

    func testSmartCleanupIncludesWindowContextAndAllowsShortHomophoneFix() {
        let instructions = DictationSmartCleanup.instructions(
            for: .message,
            targetApp: "Antigravity",
            windowTitle: "HushKey — Codex",
            vocabulary: ["Codex", "Claude"]
        )
        XCTAssertTrue(instructions.contains("in Antigravity"))
        XCTAssertTrue(instructions.contains("window: HushKey — Codex"))
        XCTAssertTrue(instructions.contains("<vocabulary>Codex, Claude</vocabulary>"))

        XCTAssertTrue(DictationSmartCleanup.isSafeSmartPolish(from: "Change and codec", to: "Change and Codex"))
        XCTAssertTrue(DictationSmartCleanup.isSafeSmartPolish(from: "Open codec", to: "Open Codex"))
    }

    func testUnverifiedPasteInsertsLeadingSpaceForConsecutiveDictations() {
        let now = Date()
        let record = TextInsertionService.UnverifiedInsertionRecord(
            processIdentifier: 42,
            bundleIdentifier: "com.openai.codex",
            trailingCharacter: "x",
            insertedAt: now
        )
        XCTAssertEqual(
            TextInsertionService.spacedAfterUnverifiedHistory(
                "But what about the other words",
                previous: record,
                processIdentifier: 42,
                bundleIdentifier: "com.openai.codex",
                now: now.addingTimeInterval(3)
            ),
            " But what about the other words"
        )
        XCTAssertEqual(
            TextInsertionService.spacedAfterUnverifiedHistory(
                ", right?",
                previous: record,
                processIdentifier: 42,
                bundleIdentifier: "com.openai.codex",
                now: now.addingTimeInterval(3)
            ),
            ", right?"
        )
        XCTAssertEqual(
            TextInsertionService.spacedAfterUnverifiedHistory(
                "Next thought",
                previous: record,
                processIdentifier: 99,
                bundleIdentifier: "com.apple.Notes",
                now: now.addingTimeInterval(3)
            ),
            "Next thought"
        )
        XCTAssertEqual(
            TextInsertionService.spacedAfterUnverifiedHistory(
                "Later thought",
                previous: record,
                processIdentifier: 42,
                bundleIdentifier: "com.openai.codex",
                now: now.addingTimeInterval(25)
            ),
            "Later thought"
        )
    }
}
