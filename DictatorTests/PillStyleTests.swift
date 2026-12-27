import SwiftUI
import XCTest
@testable import Dictator

@MainActor
final class PillStyleTests: XCTestCase {
    private let times: [TimeInterval] = stride(from: 0, to: 8, by: 0.05).map { $0 }
    private let places: [Double] = stride(from: 0, through: 1, by: 0.05).map { $0 }

    func testSilkIsTheDefaultAndAChoiceIsRemembered() throws {
        let name = "PillStyleTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(PillStyle.stored(in: defaults), .silk)
        for style in PillStyle.allCases {
            defaults.set(style.rawValue, forKey: PillStyle.storageKey)
            XCTAssertEqual(PillStyle.stored(in: defaults), style)
        }
        defaults.set("a style from a later version", forKey: PillStyle.storageKey)
        XCTAssertEqual(PillStyle.stored(in: defaults), .silk)
        XCTAssertFalse(PillStyle.storedBlackAndWhite(in: defaults))
    }

    /// "Black and white" was saved as a style for one build. It stays black and white, as Silk, and
    /// a style chosen afterwards keeps it.
    func testTheOldBlackAndWhiteStyleCarriesOver() throws {
        let name = "PillStyleTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("mono", forKey: PillStyle.storageKey)
        XCTAssertEqual(PillStyle.stored(in: defaults), .silk)
        XCTAssertTrue(PillStyle.storedBlackAndWhite(in: defaults))
        defaults.set(PillStyle.og.rawValue, forKey: PillStyle.storageKey)
        XCTAssertEqual(PillStyle.stored(in: defaults), .og)
        XCTAssertTrue(PillStyle.storedBlackAndWhite(in: defaults))
    }

    func testEveryStyleHasABlackAndWhiteVersion() {
        for style in PillStyle.allCases {
            XCTAssertFalse(style.palette(blackAndWhite: false).isBlackAndWhite)
            XCTAssertTrue(style.palette(blackAndWhite: true).isBlackAndWhite)
            XCTAssertFalse(style.palette(blackAndWhite: true).glows)
        }
    }

    // MARK: OG

    /// The first pill's own sizes, so later changes to the others never reach it.
    func testOGKeepsItsSizes() {
        let og = PillStyle.og.sizes
        XCTAssertEqual(og.height, 28)
        XCTAssertEqual(og.inset, 4)
        XCTAssertEqual(og.idle, CGSize(width: 44, height: 14))
        XCTAssertEqual(og.hover, CGSize(width: 60, height: 28))
        XCTAssertEqual(og.recorderWidth, 122)
        XCTAssertEqual(og.meterOnlyWidth, 82)
        XCTAssertEqual(og.meetingStartingWidth, 122)
        XCTAssertEqual(PillStyle.silk.sizes.meetingStartingWidth, 156)
    }

    // MARK: Dictated line

    func testTheLineKeepsTheEndAndStartsOnAWholeWord() {
        XCTAssertEqual(DictatedLine.tail(of: "Move the review"), "Move the review")
        XCTAssertEqual(DictatedLine.tail(of: "Move\nthe  review "), "Move the review")
        XCTAssertEqual(DictatedLine.tail(of: "Move the review to Thursday", limit: 14), "to Thursday")
        XCTAssertEqual(DictatedLine.tail(of: String(repeating: "a", count: 90), limit: 60).count, 60)
        XCTAssertEqual(DictatedLine.tail(of: ""), "")
    }

    /// Room for the words, the cursor after them, and nothing under × or the timer.
    func testTheCursorFollowsTheWordsAndStaysClearOfTheControls() {
        for hasControls in [true, false] {
            for hasTimer in [true, false] {
                let layout = PillStage.Layout.recording(style: .line, width: 260, hasControls: hasControls,
                                                        hasTimer: hasTimer, hasWords: true)
                let taken: CGFloat = (hasControls ? 38 : 12) + (hasTimer ? 38 : 0)
                XCTAssertEqual(layout.cursor + 36 + taken, 260)
                XCTAssertGreaterThan(layout.cursor, 130)
            }
        }
    }

    /// Without words (none yet, or Speech Recognition isn't allowed) Dictated line is Silk.
    func testDictatedLineWithoutWordsIsSilk() {
        XCTAssertEqual(PillStage.Layout.recording(style: .line, width: 152, hasControls: true, hasTimer: false, hasWords: false),
                       PillStage.Layout.recording(style: .silk, width: 152, hasControls: true, hasTimer: false, hasWords: false))
    }

    // MARK: Contour

    func testTheContourIsCalmAtItsEndsAndInSilence() {
        for time in times {
            for mode: BreathRibbon.Mode in [.live, .working, .waiting] {
                XCTAssertEqual(PillStage.swell(at: 0, energy: 1, mode: mode, time: time), 0, accuracy: 0.0001)
                XCTAssertEqual(PillStage.swell(at: 1, energy: 1, mode: mode, time: time), 0, accuracy: 0.0001)
            }
            XCTAssertTrue(places.allSatisfy { PillStage.swell(at: $0, energy: 0, mode: .live, time: time) == 0 })
        }
    }

    /// One swell, not a row of bumps: it rises once and falls once.
    func testTheContourHasOneSwell() {
        for time in times {
            let sizes = places.map { PillStage.swell(at: $0, energy: 0.8, mode: .live, time: time) }
            let peak = sizes.firstIndex(of: sizes.max() ?? 0) ?? 0
            XCTAssertEqual(Array(sizes[...peak]), sizes[...peak].sorted())
            XCTAssertEqual(Array(sizes[peak...]), sizes[peak...].sorted(by: >))
            XCTAssertLessThanOrEqual(sizes[peak], 1)
        }
    }

    func testAWhisperMovesTheContour() {
        let whisper = places.map { PillStage.swell(at: $0, energy: 0.06, mode: .live, time: nil) }.max() ?? 0
        XCTAssertGreaterThan(whisper, 0.15)
    }

    // MARK: Samples

    /// A still sample stands at its set level and starts moving from there.
    func testTheSampleVoiceStartsWhereTheStillOneStands() {
        XCTAssertEqual(PillStage.syllables(at: PillStage.stillTime), 1, accuracy: 0.0001)
        XCTAssertTrue(times.allSatisfy { (0.19...1.31).contains(PillStage.syllables(at: $0)) })
    }
}
