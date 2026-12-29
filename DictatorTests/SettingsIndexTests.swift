import XCTest
@testable import Dictator

final class SettingsIndexTests: XCTestCase {
    func testSearchFindsSettingsByNameKeywordAndSection() {
        XCTAssertEqual(SettingsIndex.matches("micro").first?.title, "Microphone")
        XCTAssertEqual(SettingsIndex.matches("dark mode").map(\.title), ["Theme"])
        XCTAssertEqual(SettingsIndex.matches("GLOBE").first?.title, "Dictation key")
        XCTAssertTrue(SettingsIndex.matches("privacy").allSatisfy { $0.section == .data })
        XCTAssertEqual(SettingsIndex.matches("lower volume").first?.title, "How quiet")
        XCTAssertEqual(SettingsIndex.matches("  "), [])
        XCTAssertEqual(SettingsIndex.matches("zebra"), [])
    }

    func testEverySectionIsReachableAndNothingIsListedTwice() {
        XCTAssertEqual(Set(SettingsIndex.entries.map(\.section)), Set(SettingsView.Section.allCases))
        XCTAssertEqual(Set(SettingsIndex.entries.map(\.id)).count, SettingsIndex.entries.count)
    }

    /// A renamed setting has to be renamed in the index too, or search would name a row that isn't there.
    func testEveryEntryNamesARowThatExists() throws {
        let views = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Dictator/Views")
        let source = try ["Hub/SettingsView.swift", "Components/DictationEngineSettings.swift"]
            .map { try String(contentsOf: views.appending(path: $0), encoding: .utf8) }.joined()
        for entry in SettingsIndex.entries {
            XCTAssertTrue(source.contains("\"\(entry.title)\""), entry.title)
        }
    }
}
