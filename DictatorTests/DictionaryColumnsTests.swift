import XCTest
@testable import Dictator

final class DictionaryColumnsTests: XCTestCase {
    func testWordsStandUnderTheirPlainFirstLetter() {
        let entries = DictionaryColumns.entries(["zebra", "Émile", "eager", "3M", "Zerodha", " Éa"])
        XCTAssertEqual(entries.map(\.letter), ["E", "Z", "#"])
        XCTAssertEqual(entries[1].words, ["zebra", "Zerodha"])
        XCTAssertEqual(entries[2].words, ["3M"])
    }

    func testColumnsKeepTheOrderAndEveryWord() {
        let words = (0..<26).flatMap { letter in
            (0...(letter % 4)).map { "\(Character(UnicodeScalar(65 + letter)!))word\($0)" }
        }
        let entries = DictionaryColumns.entries(words)
        for count in 1...5 {
            let columns = DictionaryColumns.columns(entries, count: count)
            XCTAssertLessThanOrEqual(columns.count, count)
            XCTAssertEqual(columns.flatMap { $0 }, entries)
            XCTAssertFalse(columns.contains { $0.isEmpty })
        }
    }

    func testColumnsEndAtAboutTheSameHeight() {
        let entries = (0..<12).map { DictionaryColumns.Entry(letter: "\($0)", words: ["a", "b"]) }
        XCTAssertEqual(DictionaryColumns.columns(entries, count: 4).map(\.count), [3, 3, 3, 3])
    }

    func testAFewWordsDoNotSpreadThinnerThanTheirLetters() {
        XCTAssertEqual(DictionaryColumns.columns([], count: 4), [])
        let one = DictionaryColumns.entries(["Dictator", "dictation"])
        XCTAssertEqual(DictionaryColumns.columns(one, count: 4).count, 1)
    }
}
