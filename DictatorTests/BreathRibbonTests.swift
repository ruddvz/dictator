import XCTest
import SwiftUI
@testable import Dictator

final class BreathRibbonTests: XCTestCase {
    private let times: [TimeInterval] = stride(from: 0, to: 3, by: 0.07).map { $0 }
    private let count = 33
    private var centre: Int { count / 2 }

    func testSilenceRestsAsAThinLine() {
        for time in times {
            for mode: BreathRibbon.Mode in [.rest, .live] {
                let profile = BreathRibbon.profile(count: count, energy: 0, mode: mode, time: time)
                XCTAssertEqual(profile.count, count)
                XCTAssertTrue(profile.allSatisfy { $0 >= 0 && $0 <= BreathRibbon.restThickness * 1.2 })
            }
        }
    }

    func testWhisperVisiblyOpensTheLine() {
        // A whisper barely clears the envelope's gate; the ribbon should still more than double.
        let centres = times.map { BreathRibbon.profile(count: count, energy: 0.06, mode: .live, time: $0)[centre] }
        let mean = centres.reduce(0, +) / Double(centres.count)
        XCTAssertGreaterThan(mean, BreathRibbon.restThickness * 2)
    }

    func testQuietSpeechIsClearlyVisible() {
        let peaks = times.map { BreathRibbon.profile(count: count, energy: 0.25, mode: .live, time: $0).max() ?? 0 }
        let mean = peaks.reduce(0, +) / Double(peaks.count)
        XCTAssertGreaterThan(mean, 0.45)
    }

    func testLoudSpeechStaysInBoundsAndCentreLeads() {
        var middle = 0.0, edge = 0.0
        for time in times {
            let profile = BreathRibbon.profile(count: count, energy: 1, mode: .live, time: time)
            XCTAssertTrue(profile.allSatisfy { $0 <= 1 })
            middle += profile[centre]
            edge += profile[1]
        }
        XCTAssertGreaterThan(middle, edge)
    }

    func testTheRibbonNeverLeavesItsFrame() {
        let size = CGSize(width: 58, height: 24)
        for time in times {
            for (mode, energy) in [(BreathRibbon.Mode.rest, 0.0), (.live, 0.1), (.live, 1), (.waiting, 0), (.working, 0)] {
                let edges = BreathRibbon.edges(in: size, energy: energy, mode: mode, time: time, fill: 0.96)
                XCTAssertEqual(edges.first?.centre.x, 0)
                XCTAssertEqual(edges.last?.centre.x, size.width)
                XCTAssertTrue(edges.allSatisfy { $0.half >= 0 && $0.half <= size.height / 2 })
            }
        }
    }

    func testTheVoiceRisesFasterThanItFalls() {
        let voice = VoiceSmoother()
        voice.hear(0.2, at: 0) // the room
        voice.hear(0.9, at: 0.01)
        XCTAssertEqual(voice.advance(to: 0), 0) // the first frame has no time to move in
        let risen = voice.advance(to: 0.05)
        XCTAssertGreaterThan(risen, 0.5)
        for frame in 2...20 { _ = voice.advance(to: Double(frame) * 0.05) }
        let full = voice.advance(to: 1.05)
        voice.settle()
        let fallen = voice.advance(to: 1.1)
        XCTAssertGreaterThan(fallen, full * 0.5)
        XCTAssertLessThan(fallen, full)
    }

    func testWorkingBeadTravelsAlongTheLine() {
        let early = BreathRibbon.profile(count: count, energy: 0, mode: .working, time: 0.3)
        let later = BreathRibbon.profile(count: count, energy: 0, mode: .working, time: 0.7)
        let peak = { (values: [Double]) in values.indices.max { values[$0] < values[$1] }! }
        XCTAssertLessThan(peak(early), peak(later))
        XCTAssertTrue((early + later).allSatisfy { $0 >= 0 && $0 <= 1 })
    }
}
