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

    /// macOS 27 hides menu item images, which left the card blank: the item must have room for it.
    @MainActor
    func testTheCardTakesItsFullHeightInTheRealMenu() throws {
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        let menus = NSApp.windows
            .filter { $0.responds(to: NSSelectorFromString("statusItem")) }
            .compactMap { ($0.value(forKey: "statusItem") as? NSStatusItem)?.menu }
        guard let menu = menus.first else { throw XCTSkip("No menu bar here") }
        menu.delegate?.menuNeedsUpdate?(menu)
        let card = try XCTUnwrap(menu.items.first)
        // Measured on its own, then put back.
        menu.removeItem(card)
        let alone = NSMenu()
        alone.addItem(card)
        XCTAssertGreaterThanOrEqual(alone.size.height, MenuCard.size.height)
        alone.removeItem(card)
        menu.insertItem(card, at: 0)
    }
}
