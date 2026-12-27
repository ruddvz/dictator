import XCTest
@testable import Dictator

final class AppVersionTests: XCTestCase {
    func testAPackagedBuildNamesItsVersionBuildAndCommit() {
        let version = AppVersion(info: ["CFBundleShortVersionString": "2.0.0", "DictatorReleaseName": "Silk",
                                        "CFBundleVersion": "212", "DictatorCommit": "755c6dc+"])
        XCTAssertEqual(version.line, "Version 2.0.0 Silk, build 212 (755c6dc+)")
    }

    func testMissingPartsAreLeftOut() {
        XCTAssertEqual(AppVersion(info: ["CFBundleShortVersionString": "1.0.0", "CFBundleVersion": "1"]).line,
                       "Version 1.0.0, build 1")
        XCTAssertEqual(AppVersion(info: ["CFBundleShortVersionString": "2.0.0", "DictatorCommit": "$(DICTATOR_COMMIT)"]).line,
                       "Version 2.0.0")
        XCTAssertEqual(AppVersion(info: [:]).line, "Version unknown")
    }

    func testThisBuildHasAVersionAndAName() {
        XCTAssertFalse(AppVersion.current.number.isEmpty)
        XCTAssertFalse(AppVersion.current.name.isEmpty)
    }
}
