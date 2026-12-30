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
    func testImagesAreTemplatesAndTheCardSaysWhatItShows() {
        for state in MenuBarState.allCases { XCTAssertTrue(MenuBarIcon.image(state).isTemplate) }
        let content = MenuCard.Content(state: .ready, title: "Say the word.", detail: "Hold fn and talk", words: 1)
        XCTAssertEqual(content.spoken, "Say the word. Hold fn and talk 1 word today")
    }

    /// The card used to be a picture of fixed width, which stopped short of the right edge.
    @MainActor
    func testTheCardReachesBothEdgesOfAWiderMenu() throws {
        let rows = DictatorMenu(model: AppModel()).items()
        let menu = NSMenu()
        rows.forEach(menu.addItem)
        let card = try XCTUnwrap(rows.first?.view as? MenuCardView)
        XCTAssertGreaterThanOrEqual(menu.size.height, MenuCard.height)
        XCTAssertTrue(card.autoresizingMask.contains(.width))

        card.setFrameSize(NSSize(width: 390, height: card.frame.height))
        let drawn = try XCTUnwrap(card.subviews.first)
        XCTAssertEqual(drawn.frame.minX, MenuCardView.margin.width, accuracy: 0.5)
        XCTAssertEqual(card.bounds.width - drawn.frame.maxX, MenuCardView.margin.width, accuracy: 0.5)
        XCTAssertEqual(drawn.frame.height, MenuCard.height, accuracy: 0.5)
    }

    @MainActor
    func testTheMenuNamesTheRealEngineAndTicksTheChoice() throws {
        let model = AppModel()
        let saved = model.dictationEngine
        defer { model.dictationEngine = saved }
        for engine in DictationEngine.allCases {
            model.dictationEngine = engine
            let titles = DictatorMenu(model: model).items().map(\.title)
            XCTAssertTrue(titles.contains("Engine: \(engine.title)"), engine.rawValue)
        }
        model.dictationEngine = .appleSpeech
        let row = try XCTUnwrap(DictatorMenu(model: model).items().first { $0.title.hasPrefix("Engine: ") })
        XCTAssertEqual(row.submenu?.items.filter { $0.state == .on }.map(\.title), ["Apple Speech"])
    }

    @MainActor
    func testTheMenuSaysWhetherAudioIsMutedOrLowered() {
        let model = AppModel()
        let saved = model.audioDuckingMode
        defer { model.audioDuckingMode = saved }
        model.audioDuckingMode = .duck
        XCTAssertTrue(DictatorMenu(model: model).items().contains { $0.title == "Lower Audio While Dictating" })
        model.audioDuckingMode = .mute
        XCTAssertTrue(DictatorMenu(model: model).items().contains { $0.title == "Mute Audio While Dictating" })
    }

    func testOneLongMicrophoneNameDoesNotSetTheMenusWidth() {
        XCTAssertEqual(DictatorMenu.short("MacBook Pro Microphone"), "MacBook Pro Microphone")
        let short = DictatorMenu.short("Scarlett 18i20 USB (3rd Generation) Input")
        XCTAssertLessThanOrEqual(short.count, 26)
        XCTAssertTrue(short.hasPrefix("Scarlett") && short.hasSuffix("Input") && short.contains("…"))
    }
}
