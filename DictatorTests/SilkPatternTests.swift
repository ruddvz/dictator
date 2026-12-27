import XCTest
@testable import Dictator

final class SilkPatternTests: XCTestCase {
    private let patterns: [(String, SilkPattern)] = [
        ("home", .home), ("insights", .insights), ("files", .files), ("meetings", .meetings), ("page", .page),
    ]
    private let width = 240, height = 120

    private func coverage(_ band: SilkPattern.Band, of pattern: SilkPattern, width: Int? = nil, height: Int? = nil) -> [UInt8] {
        SilkRaster.coverage(of: band, threads: pattern.threads, fadesDown: pattern.fadesDown,
                            width: width ?? self.width, height: height ?? self.height, scale: 1)
    }

    private func sum(_ pixels: [UInt8], columns: Range<Int>) -> Int {
        var total = 0
        for row in 0..<height { for column in columns { total += Int(pixels[row * width + column]) } }
        return total
    }

    func testEveryPatternDrawsEveryBandAtTheSizeAskedFor() {
        for (name, pattern) in patterns {
            XCTAssertFalse(pattern.bands.isEmpty, name)
            for band in pattern.bands {
                let pixels = coverage(band, of: pattern)
                XCTAssertEqual(pixels.count, width * height, name)
                XCTAssertTrue(pixels.contains { $0 > 0 }, "\(name) has an invisible band")
            }
        }
    }

    func testNothingIsDrawnWithoutASize() {
        let band = SilkPattern.home.bands[0]
        XCTAssertTrue(coverage(band, of: .home, width: 0, height: 10).isEmpty)
        XCTAssertTrue(coverage(band, of: .home, width: 10, height: 0).isEmpty)
    }

    /// Home's headline sits on the left, so the threads have to gather on the right.
    func testHomeLeavesTheHeadlineClear() {
        var left = 0, right = 0
        for band in SilkPattern.home.bands {
            let pixels = coverage(band, of: .home)
            left += sum(pixels, columns: 0..<(width / 3))
            right += sum(pixels, columns: (width * 2 / 3)..<width)
        }
        XCTAssertGreaterThan(right, left * 3)
    }

    /// The silk behind a page title has to be gone before the page's content starts.
    func testThePageWashFadesDown() {
        XCTAssertTrue(SilkPattern.page.fadesDown)
        for band in SilkPattern.page.bands {
            let pixels = coverage(band, of: .page)
            let lastRows = pixels.suffix(width * 4)
            XCTAssertLessThan(lastRows.max() ?? 0, 8)
        }
    }

    func testStrengthIsLinearBetweenStopsAndHoldsPastTheEnds() {
        var band = SilkPattern.home.bands[0]
        band.stops = [.init(x: 0.2, alpha: 0), .init(x: 0.6, alpha: 0.4)]
        XCTAssertEqual(band.alpha(x: 0), 0, accuracy: 0.0001)
        XCTAssertEqual(band.alpha(x: 0.4), 0.2, accuracy: 0.0001)
        XCTAssertEqual(band.alpha(x: 1), 0.4, accuracy: 0.0001)
    }

    /// Core Animation expects colour already multiplied by alpha; a brighter channel would glow wrong.
    func testTintedPixelsArePremultiplied() {
        let bytes = SilkRaster.tinted([0, 128, 255], red: 1, green: 0.5, blue: 0)
        XCTAssertEqual(bytes.count, 12)
        XCTAssertEqual(Array(bytes[0..<4]), [0, 0, 0, 0])
        XCTAssertEqual(bytes[7], 128)
        XCTAssertEqual(bytes[11], 255)
        for pixel in stride(from: 0, to: bytes.count, by: 4) {
            XCTAssertLessThanOrEqual(max(bytes[pixel], bytes[pixel + 1], bytes[pixel + 2]), bytes[pixel + 3])
        }
    }

    func testAWhisperAlreadyMovesTheSilk() {
        XCTAssertEqual(SilkView.energy(level: 0), 0)
        XCTAssertEqual(SilkView.energy(level: 1), 1)
        XCTAssertEqual(SilkView.energy(level: 4), 1)
        XCTAssertGreaterThan(SilkView.energy(level: 0.1), 0.2)
    }

    func testHomeGreetsByTheClock() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        func greeting(_ hour: Int) throws -> String {
            let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 5, day: 4, hour: hour)))
            return HomeStage.greeting(now: date, calendar: calendar)
        }
        XCTAssertEqual(try greeting(4), "Good evening")
        XCTAssertEqual(try greeting(5), "Good morning")
        XCTAssertEqual(try greeting(12), "Good afternoon")
        XCTAssertEqual(try greeting(17), "Good evening")
    }
}
