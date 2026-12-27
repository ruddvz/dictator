@testable import Dictator
import XCTest

final class DictatorMarkTests: XCTestCase {
    private let angles = stride(from: -Double.pi / 2, through: Double.pi / 2, by: Double.pi / 180)

    func testTheBowlStaysInsideTheMark() {
        for thickness in [MarkGeometry.rest, MarkGeometry.live] {
            for angle in angles {
                for s in [0.0, 0.5, 1.0] {
                    let point = MarkGeometry.bowl(s, angle, thickness: thickness)
                    // Never over the cursor, never past the furthest point, never taller than the cursor.
                    XCTAssertGreaterThanOrEqual(point.x, MarkGeometry.gap - 1e-9)
                    XCTAssertLessThanOrEqual(point.x, MarkGeometry.gap + MarkGeometry.reach + 1e-9)
                    XCTAssertLessThanOrEqual(abs(point.y), 0.5)
                }
            }
        }
    }

    func testListeningFillsTheBowlTowardsTheCursor() {
        let rest = MarkGeometry.bowl(0, 0, thickness: MarkGeometry.rest)
        let live = MarkGeometry.bowl(0, 0, thickness: MarkGeometry.live)
        XCTAssertLessThan(live.x, rest.x)
        // Only the inner edge moves, so the mark keeps its outline.
        XCTAssertEqual(MarkGeometry.bowl(1, 0.4, thickness: MarkGeometry.rest).x,
                       MarkGeometry.bowl(1, 0.4, thickness: MarkGeometry.live).x, accuracy: 1e-9)
    }

    /// The same points `Scripts/brand/mark.mjs` gives, so the app and its icon can't drift apart.
    func testMatchesTheBrandScript() {
        for (s, angle, thickness, x, y) in [
            (0.0, 0.0, 0.4, 0.385000, 0.000000),
            (1.0, 0.0, 0.4, 0.785000, 0.000000),
            (0.0, 0.9, 0.4, 0.352945, 0.382264),
            (0.5, -1.2, 0.58, 0.314213, -0.454835),
            (1.0, 0.9, 0.58, 0.557261, 0.382264),
        ] {
            let point = MarkGeometry.bowl(s, angle, thickness: thickness)
            XCTAssertEqual(point.x, x, accuracy: 1e-5)
            XCTAssertEqual(point.y, y, accuracy: 1e-5)
        }
    }
}
