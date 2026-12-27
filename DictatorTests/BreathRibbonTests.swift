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

    func testWorkingBeadTravelsAlongTheLine() {
        let early = BreathRibbon.profile(count: count, energy: 0, mode: .working, time: 0.3)
        let later = BreathRibbon.profile(count: count, energy: 0, mode: .working, time: 0.7)
        let peak = { (values: [Double]) in values.indices.max { values[$0] < values[$1] }! }
        XCTAssertLessThan(peak(early), peak(later))
        XCTAssertTrue((early + later).allSatisfy { $0 >= 0 && $0 <= 1 })
    }
}
