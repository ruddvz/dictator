import XCTest
@testable import Dictator

final class PillVoiceTests: XCTestCase {
    private let times: [TimeInterval] = stride(from: 0, to: 3, by: 0.05).map { $0 }

    func testThreadsNeverLeaveTheSilk() {
        let size = CGSize(width: 58, height: 24)
        for time in times {
            let edges = BreathRibbon.edges(in: size, energy: 0.8, mode: .live, time: time, fill: 0.96)
            let top = edges.map { $0.centre.y - $0.half }.min() ?? 0
            let bottom = edges.map { $0.centre.y + $0.half }.max() ?? 0
            for index in 0..<PillVoice.threads {
                let bounds = PillVoice.thread(index, along: edges, time: time).boundingRect
                XCTAssertGreaterThanOrEqual(bounds.minY, top - 0.01)
                XCTAssertLessThanOrEqual(bounds.maxY, bottom + 0.01)
            }
        }
    }

    func testTheCursorStandsTallerWithTheVoice() {
        let quiet = PillVoice.cursor(energy: 0, mode: .live, time: 0)
        let whisper = PillVoice.cursor(energy: 0.1, mode: .live, time: 0)
        let full = PillVoice.cursor(energy: 1, mode: .live, time: 0)
        XCTAssertGreaterThan(whisper.height, quiet.height + 0.5)
        XCTAssertGreaterThan(full.height, whisper.height)
        XCTAssertLessThan(full.height, FloatingPillView.Metrics.height)
    }

    func testTheCursorBlinksOnlyWhileTheMicrophoneOpens() {
        let waiting = times.map { PillVoice.cursor(energy: 0, mode: .waiting, time: $0).opacity }
        XCTAssertLessThan(waiting.min() ?? 1, 0.4)
        XCTAssertEqual(waiting.max() ?? 0, 1, accuracy: 0.001)
        for mode: BreathRibbon.Mode in [.rest, .live, .working] {
            XCTAssertTrue(times.allSatisfy { PillVoice.cursor(energy: 0.5, mode: mode, time: $0).opacity == 1 })
        }
    }

    /// The beat belongs to the bead: the cursor is tallest as the bead arrives.
    func testTheCursorBeatsAsTheBeadArrives() {
        let tallest = times.max { PillVoice.cursor(energy: 0, mode: .working, time: $0).height
            < PillVoice.cursor(energy: 0, mode: .working, time: $1).height } ?? 0
        XCTAssertEqual(BreathRibbon.bead(mode: .working, time: tallest), 1, accuracy: 0.1)
    }

    /// Reduce Motion passes no time: nothing blinks or beats.
    func testReduceMotionHoldsTheCursorStill() {
        for mode: BreathRibbon.Mode in [.waiting, .working] {
            let cursor = PillVoice.cursor(energy: 0, mode: mode, time: nil)
            XCTAssertEqual(cursor.height, PillVoice.cursor(energy: 0, mode: .rest, time: nil).height)
            XCTAssertEqual(cursor.opacity, 1)
        }
    }

    func testTheConfirmationReadsTheSameWithAndWithoutAnIcon() {
        XCTAssertEqual(TypedConfirmation.words(verb: "Typed", appName: "Notes", hasIcon: false), ["Typed into Notes"])
        XCTAssertEqual(TypedConfirmation.words(verb: "Typed", appName: "Notes", hasIcon: true).joined(separator: " "), "Typed into Notes")
        XCTAssertEqual(TypedConfirmation.words(verb: "Pasted", appName: nil, hasIcon: false), ["Pasted"])
    }
}
