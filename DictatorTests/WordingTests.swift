import XCTest
@testable import Dictator

final class WordingTests: XCTestCase {
    func testTheDailyLineHoldsAllDayAndChangesOvernight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let morning = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 6)))
        let night = morning.addingTimeInterval(17 * 3600)
        XCTAssertEqual(Wording.today(morning, calendar: calendar), Wording.today(night, calendar: calendar))
        XCTAssertNotEqual(Wording.today(morning, calendar: calendar),
                          Wording.today(morning.addingTimeInterval(86_400), calendar: calendar))
    }

    func testRanksRiseWithWords() {
        XCTAssertEqual(SpeakerRank.current(words: 0).title, "Soft-spoken")
        XCTAssertEqual(SpeakerRank.current(words: 999).title, "Soft-spoken")
        XCTAssertEqual(SpeakerRank.current(words: 1_000).title, "Spokesperson")
        XCTAssertEqual(SpeakerRank.current(words: 1_000_000).title, "Dictator for Life")
        XCTAssertEqual(SpeakerRank.all.map(\.words), SpeakerRank.all.map(\.words).sorted())
        XCTAssertEqual(SpeakerRank.progress(words: 999), "1 word to Spokesperson")
        XCTAssertNil(SpeakerRank.next(words: 100_000))
    }

    func testEveryCleanupLevelShowsWhatItStrikesOut() {
        func struck(_ level: CleanupLevel) -> [String] {
            CleanupPreview.words(raw: level.sampleBefore, cleaned: level.sampleAfter(hasAI: false))
                .filter(\.removed).map(\.text)
        }
        XCTAssertEqual(struck(.raw), [])
        XCTAssertEqual(struck(.clean), ["Um,", "like,", "four", "PM,", "no", "actually"])
        XCTAssertEqual(struck(.polished), struck(.clean))
    }
}
