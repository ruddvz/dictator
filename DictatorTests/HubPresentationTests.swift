import XCTest
@testable import Dictator

/// Small pure pieces of the hub's pages: dates, and where the sheet starts.
@MainActor
final class HubPresentationTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current // `formatted` uses the current zone
        calendar.firstWeekday = 1
        return calendar
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    func testDayTitlesNameTheYearOnlyWhenItIsNotThisOne() throws {
        let now = try day(2026, 1, 2)
        XCTAssertEqual(DictationView.dayTitle(now, now: now, calendar: calendar), "Today")
        XCTAssertEqual(DictationView.dayTitle(try day(2026, 1, 1), now: now, calendar: calendar), "Yesterday")
        XCTAssertTrue(DictationView.dayTitle(try day(2025, 12, 20), now: now, calendar: calendar).contains("2025"))
        let later = try day(2026, 6, 10)
        XCTAssertFalse(DictationView.dayTitle(try day(2026, 6, 1), now: later, calendar: calendar).contains("2026"))
    }

    func testTheSheetLeavesRoomToWorkInTheSmallestWindow() {
        for screen in ContentView.mainScreens + [.settings] {
            for isRecording in [false, true] {
                let small = HubBand.height(for: screen, isRecording: isRecording, windowHeight: 680)
                let large = HubBand.height(for: screen, isRecording: isRecording, windowHeight: 1_200)
                XCTAssertLessThanOrEqual(small, 680 * Theme.bandShare + 1, "\(screen)")
                XCTAssertGreaterThanOrEqual(small, Theme.bandShort, "\(screen)")
                XCTAssertGreaterThanOrEqual(large, small, "\(screen)")
            }
        }
        XCTAssertEqual(HubBand.height(for: .dictation, windowHeight: 1_200), Theme.bandHome)
        XCTAssertGreaterThan(HubBand.height(for: .meetings, isRecording: true, windowHeight: 900),
                             HubBand.height(for: .meetings, windowHeight: 900))
    }

    func testALongStreakNamesTheDateItBeganNotAWeekday() throws {
        let now = try day(2026, 12, 27)
        XCTAssertEqual(Notice.streakStart(3, now: now, calendar: calendar), now.addingTimeInterval(-2 * 86_400).formatted(.dateTime.weekday(.wide)))
        XCTAssertTrue(Notice.streakStart(40, now: now, calendar: calendar).contains("18"))
    }
}
