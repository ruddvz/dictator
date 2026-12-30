import SwiftUI
import XCTest
@testable import Dictator

/// Draws the real window to PNG, page by page, when TEST_RUNNER_DICTATOR_SNAPSHOT_DIR is set, for
/// design reviews: with a year of dictations on record, with nothing at all, and at the smallest size
/// the window allows. Skipped otherwise.
@MainActor
final class HubSnapshotTests: XCTestCase {
    private static let environment = ProcessInfo.processInfo.environment
    private static var directory: String? {
        environment["DICTATOR_SNAPSHOT_DIR"] ?? environment["TEST_RUNNER_DICTATOR_SNAPSHOT_DIR"]
    }

    private static let small = CGSize(width: 980, height: 680)
    /// Set by `Scripts/readme-shots.sh`: nothing about this Mac or its owner goes in the picture.
    private static let isPicture = ProcessInfo.processInfo.environment["DICTATOR_PICTURES"] != nil

    /// Settings are read through the argument domain, which wins over what is saved and is never
    /// written, so drawing the pages can't touch the settings of whoever runs the tests.
    private static let settings: [String: Any] = [
        "dictationTerms": "Aarav, Anthropic, Devanagari, Dictator, Figma, FluidAudio, Hyderabad, kubectl, Meera, Miro, "
            + "Nandini, Notion, Parakeet, Postgres, Raycast, Supabase, SwiftUI, Tailscale, Vikram, WhatsApp, Whisper",
        "dictationSnippets": "my email => hello@example.com\nsign off => Speak soon, and thank you.",
        "saveDictationHistory": true, "sidebarCollapsed": false, "showsSilentLab": false,
    ]

    override func tearDown() async throws {
        // Removing the argument domain does nothing, so its keys are taken out and it is set again.
        // Otherwise the sample settings stay in force for every test that runs after this one.
        await MainActor.run {
            var domain = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
            for key in Array(Self.settings.keys) + [AppearancePreference.storageKey, "settingsSection"] {
                domain[key] = nil
            }
            UserDefaults.standard.setVolatileDomain(domain, forName: UserDefaults.argumentDomain)
        }
        try? FileManager.default.removeItem(at: MeetingNotesStore.url)
    }

    func testRenderHubScreens() throws {
        guard let directory = Self.directory else {
            throw XCTSkip("Set TEST_RUNNER_DICTATOR_SNAPSHOT_DIR to render hub snapshots")
        }
        let pages = ContentView.mainScreens + [.settings]
        let empty = try makeModel(isEmpty: true)
        for screen in pages + ContentView.labScreens {
            try draw(empty, screen, "empty", size: Theme.windowSize, in: directory)
        }
        let full = try makeModel(isEmpty: false)
        // Sample text for Transforms to show before and after.
        let rewrite = "Could we move the review to Thursday? I’ll send Meera the final hero before lunch."
        for screen in pages {
            if screen == .transforms {
                full.editCurrentDictation("so um can we move the review to Thursday I will send the final hero to Meera before lunch",
                                          offersCorrectionLearning: false)
            }
            defer { if screen == .transforms { full.editCurrentDictation("", offersCorrectionLearning: false) } }
            // The year's ranking needs a taller window to show its whole key.
            let height = Theme.windowSize.height + (screen == .insights && Self.isPicture ? 120 : 0)
            try draw(full, screen, "full", size: CGSize(width: Theme.windowSize.width, height: height),
                     rewrite: screen == .transforms && Self.isPicture ? rewrite : nil, in: directory)
            try draw(full, screen, "small", size: Self.small, in: directory)
        }
        for section in [SettingsView.Section.shortcuts, .appearance, .about] {
            try draw(full, .settings, "full-\(section.id.lowercased())", section: section, size: Theme.windowSize, in: directory)
        }
    }

    private func makeModel(isEmpty: Bool) throws -> AppModel {
        let temp = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        let history = temp.appending(path: "h.json"), files = temp.appending(path: "f.json")
        try? FileManager.default.removeItem(at: MeetingNotesStore.url)
        UserDefaults.standard.setVolatileDomain(isEmpty ? [:] : Self.settings, forName: UserDefaults.argumentDomain)
        if !isEmpty {
            try DictationHistoryStore.save(Self.dictations, to: history)
            try UsageLedgerStore.save(Self.ledger, to: temp.appending(path: "usage.json"))
            try FileTranscriptionSessionStore.save(Self.transcripts, to: files)
            try MeetingNotesStore.save(Self.meetings, to: MeetingNotesStore.url)
        }
        return AppModel(dictationHistoryURL: history, fileTranscriptionHistoryURL: files)
    }

    private func draw(_ model: AppModel, _ screen: AppModel.Screen, _ name: String,
                      section: SettingsView.Section = .dictation, size: CGSize, rewrite: String? = nil,
                      in directory: String) throws {
        model.screen = screen
        for appearance in [AppearancePreference.light, .dark] {
            var domain = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
            domain[AppearancePreference.storageKey] = appearance.rawValue
            domain["settingsSection"] = section.rawValue
            UserDefaults.standard.setVolatileDomain(domain, forName: UserDefaults.argumentDomain)
            // Off screen, animations never finish, so pages are drawn as they end up.
            let page = ContentView().environment(model)
                .environment(\.isPicture, Self.isPicture)
                .environment(\.pictureRewrite, rewrite)
                .transaction { $0.animation = nil; $0.disablesAnimations = true }
            let hosting = NSHostingView(rootView: page.frame(width: size.width, height: size.height))
            hosting.frame = CGRect(origin: .zero, size: size)
            // A real (off-screen) window, so scroll views and AppKit controls draw.
            let window = NSWindow(contentRect: hosting.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: appearance == .dark ? .darkAqua : .aqua)
            window.contentView = hosting
            window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
            window.orderFrontRegardless()
            hosting.layoutSubtreeIfNeeded()
            // Long enough for the page to arrive, the figures to count up and the year to unroll.
            RunLoop.main.run(until: Date().addingTimeInterval(1.6))
            defer { window.orderOut(nil) }
            let rep = try XCTUnwrap(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds), "\(screen) \(name)")
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
            let png = try XCTUnwrap(rep.representation(using: .png, properties: [:]), "\(screen) \(name)")
            try png.write(to: URL(fileURLWithPath: directory)
                .appending(path: "hub-\(screen.id)-\(name)-\(appearance.rawValue.lowercased()).png"))
        }
    }

    // MARK: Samples

    private static func ago(days: Double, hours: Double = 0) -> Date {
        Date().addingTimeInterval(-(days * 24 + hours) * 3_600)
    }

    private static let dictations: [DictationHistoryEntry] = [
        .init(createdAt: ago(days: 0, hours: 0.05), text: "Let’s move the review to Thursday and send the final hero to Meera before lunch.",
              rawText: "um let’s move the review to Wednesday no Thursday and send the final hero to Meera before lunch",
              duration: 7, appName: "Slack"),
        .init(createdAt: ago(days: 0, hours: 0.1), text: "Thanks for the quick turnaround. The numbers look right to me, so let’s go ahead.",
              duration: 6, appName: "Mail"),
        .init(createdAt: ago(days: 0, hours: 0.15), text: "Running ten minutes late, start without me.", duration: 3, appName: "Messages"),
        .init(createdAt: ago(days: 1, hours: 1), text: "The voice ribbon stays as the mark. Copy moves to second person throughout, "
                + "and the settings page loses two sections. I’d rather ship four pages that are right than seven that are nearly right, "
                + "so files and meetings can wait a week. Can somebody check the empty states at the smallest window size before we call it done?",
              duration: 24, appName: "Notes"),
        .init(createdAt: ago(days: 1, hours: 3), text: "Add retry with backoff to the upload queue.", duration: 4, appName: "Xcode"),
    ]

    private static var ledger: UsageLedger {
        var ledger = UsageLedger()
        let kinds: [UsageCategory] = [.work, .work, .email, .personal, .work, .code, .other]
        for day in 0..<300 where day % 7 != 5 && day % 11 != 0 || day == 0 {
            // Today's figure matches the three dictations above.
            let words = day == 0 ? 37 : 90 + (day * 137 + day * day * 31) % 640
            ledger.record(words: words, seconds: Double(words) / 148 * 60, wordsCleaned: words / 24,
                          category: kinds[day % kinds.count], at: ago(days: Double(day)))
        }
        return ledger
    }

    private static let transcripts: [FileTranscriptionSession] = [
        .init(createdAt: ago(days: 1), sourceName: "Interview with Nandini.m4a", engine: .parakeet, languageIdentifier: "en-US",
              text: "So the first thing I noticed was how quiet the room was.", cues: []),
        .init(createdAt: ago(days: 4), sourceName: "Budget call.mov", engine: .apple, languageIdentifier: "en-US",
              text: "Let’s start with the travel line, because it is the largest.",
              cues: [SubtitleCue(start: 0, duration: 1_860, text: "Let’s start with the travel line.")]),
    ]

    private static let meetings: [MeetingNote] = [
        .init(createdAt: ago(days: 0, hours: 3), duration: 2_520, title: "Design review",
              transcript: String(repeating: "We went through the hero and agreed it needs one idea, not three. ", count: 12),
              summary: "We agreed the hero needs one idea, not three. The voice ribbon stays as the mark, and the settings page loses two sections.",
              actionItems: "Final hero: Meera, by Thursday\nCut the settings list to six: Vikram"),
        .init(createdAt: ago(days: 3), duration: 1_500, title: "Weekly planning", transcript: "Files first, then meetings.",
              summary: "Files first, then meetings.", actionItems: ""),
        .init(createdAt: ago(days: 12), duration: 1_080, title: "Call with Aarav", transcript: "A short catch-up.",
              summary: "", actionItems: ""),
    ]
}
