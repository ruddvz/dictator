import XCTest
@testable import Dictator

final class VoiceYearTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    func testANewUserSeesASeasonEndingToday() throws {
        let today = try day(2026, 12, 27)
        let year = VoiceYear(words: [today: 40], now: today.addingTimeInterval(9 * 3600), calendar: calendar)
        XCTAssertEqual(year.days.count, VoiceYear.shortest)
        XCTAssertEqual(year.days.last, VoiceYear.Day(date: today, words: 40, level: 1))
        XCTAssertEqual(year.spokenDays, 1)
        XCTAssertFalse(year.isWholeYear)
    }

    func testItGrowsWithTheRecordAndStopsAtAYear() throws {
        let today = try day(2026, 12, 27)
        let spring = VoiceYear(words: [try day(2026, 8, 1): 10, today: 5], now: today, calendar: calendar)
        XCTAssertEqual(spring.days.first?.date, try day(2026, 8, 1))
        let years = VoiceYear(words: [try day(2024, 1, 1): 10_000, today: 5], now: today, calendar: calendar)
        XCTAssertEqual(years.days.count, VoiceYear.longest)
        XCTAssertTrue(years.isWholeYear)
        // The tallest bar is the most talkative day on show, not one that has scrolled off.
        XCTAssertEqual(years.days.last?.level, 1)
    }

    func testQuietDaysStayFlatAndSmallOnesStillShow() throws {
        let today = try day(2026, 12, 27), yesterday = try day(2026, 12, 26)
        let year = VoiceYear(words: [yesterday: 1_000, today: 10], now: today, calendar: calendar)
        XCTAssertEqual(year.days[year.days.count - 3].level, 0)
        XCTAssertGreaterThan(try XCTUnwrap(year.days.last).level, 0.05)
        XCTAssertLessThan(try XCTUnwrap(year.days.last).level, 0.1)
    }

    func testMonthsAreNamedOnceEachWithRoomForTheName() throws {
        let year = VoiceYear(words: [try day(2025, 1, 1): 1], now: try day(2026, 12, 27), calendar: calendar)
        XCTAssertGreaterThanOrEqual(year.months.count, 11)
        for (a, b) in zip(year.months, year.months.dropFirst()) {
            XCTAssertGreaterThanOrEqual(b.index - a.index, 15)
        }
    }

    func testNothingSaidIsAFlatSeason() throws {
        let year = VoiceYear(words: [:], now: try day(2026, 12, 27), calendar: calendar)
        XCTAssertEqual(year.days.count, VoiceYear.shortest)
        XCTAssertEqual(year.spokenDays, 0)
        XCTAssertTrue(year.days.allSatisfy { $0.level == 0 })
    }
}
