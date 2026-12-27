import XCTest
@testable import Dictator

@MainActor
final class PillStageTests: XCTestCase {
    private let times: [TimeInterval] = stride(from: 0, to: 8, by: 0.05).map { $0 }
    private let places: [Double] = stride(from: 0, through: 1, by: 0.05).map { $0 }

    /// The tallest the silk stands at one moment, as a share of the capsule.
    private func spread(energy: Double, mode: BreathRibbon.Mode = .live, time: TimeInterval?) -> Double {
        let edges = (0..<PillStage.folds).flatMap { index in
            places.map { PillStage.fold(index, at: $0, energy: energy, mode: mode, time: time) }
        }
        let all = edges.flatMap { [$0.upper, $0.lower] }
        return (all.max() ?? 0) - (all.min() ?? 0)
    }

    private func average(energy: Double, mode: BreathRibbon.Mode = .live) -> Double {
        times.map { spread(energy: energy, mode: mode, time: $0) }.reduce(0, +) / Double(times.count)
    }

    func testTheSilkNeverTouchesTheCapsulesEdge() {
        for time in times {
            for mode: BreathRibbon.Mode in [.live, .working, .waiting] {
                XCTAssertLessThan(spread(energy: 1, mode: mode, time: time), 1)
            }
        }
    }

    func testTheSilkLeavesTheCursorFromOnePoint() {
        for index in 0..<PillStage.folds {
            let start = PillStage.fold(index, at: 0, energy: 1, mode: .live, time: 3)
            XCTAssertEqual(start.upper, 0, accuracy: 0.0001)
            XCTAssertEqual(start.lower, 0, accuracy: 0.0001)
            let end = PillStage.fold(index, at: 1, energy: 1, mode: .live, time: 3, gathers: 1)
            XCTAssertEqual(end.upper, 0, accuracy: 0.0001)
            XCTAssertEqual(end.lower, 0, accuracy: 0.0001)
        }
    }

    /// Dictator hears whispers, so a whisper has to be plain to see, and a full voice has to fill the pill.
    func testAWhisperShowsAndAFullVoiceFillsThePill() {
        let silent = average(energy: 0), whisper = average(energy: 0.06), full = average(energy: 1)
        XCTAssertGreaterThan(whisper, silent * 1.5)
        XCTAssertGreaterThan(full, whisper * 1.3)
        XCTAssertGreaterThan(full, 0.6)
        XCTAssertLessThan(silent, 0.3)
    }

    func testWritingRunsIntoTheCursorAndWaitingRunsAway() {
        XCTAssertLessThan(PillStage.pulse(mode: .working, time: 0.6), PillStage.pulse(mode: .working, time: 0.3))
        XCTAssertGreaterThan(PillStage.pulse(mode: .waiting, time: 0.6), PillStage.pulse(mode: .waiting, time: 0.3))
        let tallest = times.max { PillStage.cursor(energy: 0, mode: .working, time: $0).height
            < PillStage.cursor(energy: 0, mode: .working, time: $1).height } ?? 0
        XCTAssertEqual(PillStage.pulse(mode: .working, time: tallest), 0, accuracy: 0.05)
    }

    func testTheCursorStandsTallerWithTheVoiceAndStaysInside() {
        let quiet = PillStage.cursor(energy: 0, mode: .live, time: 0).height
        let whisper = PillStage.cursor(energy: 0.1, mode: .live, time: 0).height
        let full = PillStage.cursor(energy: 1, mode: .live, time: 0).height
        XCTAssertGreaterThan(whisper, quiet)
        XCTAssertGreaterThan(full, whisper)
        XCTAssertLessThan(full, 0.65)
    }

    func testTheCursorBlinksOnlyWhileTheMicrophoneOpens() {
        let waiting = times.map { PillStage.cursor(energy: 0, mode: .waiting, time: $0).opacity }
        XCTAssertLessThan(waiting.min() ?? 1, 0.4)
        XCTAssertEqual(waiting.max() ?? 0, 1, accuracy: 0.001)
        for mode: BreathRibbon.Mode in [.rest, .live, .working] {
            XCTAssertTrue(times.allSatisfy { PillStage.cursor(energy: 0.5, mode: mode, time: $0).opacity == 1 })
        }
    }

    /// Reduce Motion passes no time: nothing travels, blinks or beats, and the voice still shows.
    func testReduceMotionStillShowsTheVoice() {
        for mode: BreathRibbon.Mode in [.waiting, .working] {
            XCTAssertEqual(spread(energy: 0, mode: mode, time: nil), spread(energy: 0, mode: .rest, time: nil), accuracy: 0.0001)
            XCTAssertEqual(PillStage.cursor(energy: 0, mode: mode, time: nil).opacity, 1)
        }
        XCTAssertGreaterThan(spread(energy: 0.5, time: nil), spread(energy: 0, time: nil) * 1.5)
    }

    /// The silk stops where it is and carries on from there, even after an hour at rest.
    func testTheClockPausesInsteadOfJumping() {
        let clock = PillStage.Clock()
        XCTAssertEqual(clock.advance(to: 100, isStill: false), PillStage.stillTime, accuracy: 0.0001)
        XCTAssertEqual(clock.advance(to: 100.04, isStill: false), PillStage.stillTime + 0.04, accuracy: 0.0001)
        let resting = clock.advance(to: 200, isStill: true)
        XCTAssertEqual(resting, PillStage.stillTime + 0.04, accuracy: 0.0001)
        XCTAssertEqual(clock.advance(to: 3_800, isStill: false), resting + 0.05, accuracy: 0.0001)
    }

    func testTheTickLandsWhereTheCursorStood() {
        XCTAssertEqual(TypedConfirmation.margin + 7, FloatingPillView.Metrics.cursor)
    }

    func testTheConfirmationReadsTheSameWithAndWithoutAnIcon() {
        XCTAssertEqual(TypedConfirmation.words(verb: "Typed", appName: "Notes", hasIcon: false), ["Typed into Notes"])
        XCTAssertEqual(TypedConfirmation.words(verb: "Typed", appName: "Notes", hasIcon: true).joined(separator: " "), "Typed into Notes")
        XCTAssertEqual(TypedConfirmation.words(verb: "Pasted", appName: nil, hasIcon: false), ["Pasted"])
    }
}
