import XCTest
@testable import Dictator

/// Small pure pieces of the hub's pages: dates, chart labels and the Files page's restore rule.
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

    func testHeatmapNamesEachMonthOnceWithRoomForTheLabel() throws {
        let lastColumn = try day(2026, 12, 27) // a Sunday
        let labels = InsightsHeatmap.monthLabels(weeks: 53, lastColumnStart: lastColumn, calendar: calendar)
        let columns = labels.keys.sorted()
        XCTAssertGreaterThanOrEqual(columns.count, 11)
        XCTAssertTrue(columns.allSatisfy { (0..<53).contains($0) })
        for (a, b) in zip(columns, columns.dropFirst()) { XCTAssertGreaterThanOrEqual(b - a, 3) }
    }

    /// Clear has to stick: the page used to be able to bring the newest transcript straight back.
    func testClearedFilesPageDoesNotRestoreTheLatestTranscript() {
        let workspace = FileTranscriptionWorkspace()
        XCTAssertTrue(workspace.shouldRestoreLatest(isBusy: false))
        workspace.isCleared = true
        XCTAssertFalse(workspace.shouldRestoreLatest(isBusy: false))
    }
}
