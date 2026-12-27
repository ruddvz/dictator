import AppKit
import XCTest
@testable import Dictator

final class MenuBarTests: XCTestCase {
    /// The icon is one colour, so two states that share a shape would look the same.
    func testStatesThatMeanDifferentThingsLookDifferent() {
        let shapes = [MenuBarState.ready, .listening, .writing, .meeting, .paused, .attention].map { MenuBarIcon.shape($0) }
        for (index, shape) in shapes.enumerated() {
            XCTAssertFalse(shapes.dropFirst(index + 1).contains(shape))
        }
    }

    func testTheVoiceSwellsWithoutReachingTheCursor() {
        let sizes = (0..<MenuBarIcon.steps).map { MenuBarIcon.shape(.listening, step: $0).bowl }
        XCTAssertEqual(sizes, sizes.sorted())
        XCTAssertGreaterThan(sizes[0], MarkGeometry.rest)
        for size in sizes {
            XCTAssertGreaterThan(MarkGeometry.bowl(0, 0, thickness: size).x * MenuBarIcon.height, 1)
        }
    }

    func testAWhisperMovesTheIconAndEveryLevelHasASize() {
        XCTAssertEqual(MenuBarIcon.step(level: 0), 0)
        XCTAssertGreaterThan(MenuBarIcon.step(level: 0.12), 0)
        XCTAssertEqual(MenuBarIcon.step(level: 1), MenuBarIcon.steps - 1)
        XCTAssertEqual(MenuBarIcon.step(level: 9), MenuBarIcon.steps - 1)
    }

    /// The meeting dot sits in the space between the cursor and the voice, touching neither.
    func testTheMeetingDotHasRoom() {
        let space = MarkGeometry.bowl(0, 0, thickness: MenuBarIcon.shape(.meeting).bowl).x * MenuBarIcon.height
        XCTAssertGreaterThan(space, MenuBarIcon.dotSize + 1.5)
    }

    func testOnlyTheReadyCardPlays() {
        for state in MenuBarState.allCases where state != .ready {
            XCTAssertFalse(Wording.dailyLines.contains(state.title()), "\(state)")
        }
        XCTAssertEqual(MenuBarState.ready.detail(instruction: "Hold fn and talk"), "Hold fn and talk")
    }

    @MainActor
    func testImagesAreTemplatesAndTheCardSaysWhatItShows() throws {
        for state in MenuBarState.allCases { XCTAssertTrue(MenuBarIcon.image(state).isTemplate) }
        let content = MenuCard.Content(state: .ready, title: "Say the word.", detail: "Hold fn and talk", words: 1)
        XCTAssertEqual(content.spoken, "Say the word. Hold fn and talk 1 word today")
        let image = try XCTUnwrap(MenuCard.image(content))
        XCTAssertEqual(image.size.width, MenuCard.size.width, accuracy: 0.5)
        XCTAssertEqual(image.size.height, MenuCard.size.height, accuracy: 0.5)
    }

    #if compiler(>=6.4)
    /// macOS 27 hides menu item pictures by default, which left the card blank.
    @MainActor
    func testTheCardAsksToStayVisibleAndOtherPicturesAreLeftAlone() throws {
        guard #available(macOS 27.0, *) else { throw XCTSkip("Menus hide pictures from macOS 27") }
        let menu = NSMenu()
        let card = NSMenuItem()
        card.image = NSImage(size: MenuCard.size)
        let other = NSMenuItem()
        other.image = NSImage(size: NSSize(width: 16, height: 16))
        menu.items = [card, other]
        MenuCard.keepVisible(in: menu)
        XCTAssertEqual(card.preferredImageVisibility, .visible)
        XCTAssertEqual(other.preferredImageVisibility, .automatic)
    }
    #endif
}
