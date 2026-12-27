import AppKit
import SwiftUI
import XCTest
@testable import Dictator

/// Every text colour has to stay readable on every surface text is set on, in both appearances.
@MainActor
final class ThemeContrastTests: XCTestCase {
    private let surfaces: [(String, Color)] = [
        ("paper", Theme.paper), ("sheet", Theme.sheet), ("card", Theme.card), ("well", Theme.well),
    ]
    private let text: [(String, Color)] = [
        ("ink", Theme.ink), ("ink2", Theme.ink2), ("ink3", Theme.ink3), ("signal", Theme.signal),
        ("finishing", Theme.finishing), ("success", Theme.success), ("danger", Theme.danger),
    ]

    func testTextMeetsWCAGAAOnEverySurface() throws {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            for (surfaceName, surface) in surfaces {
                for (name, color) in text {
                    let ratio = try contrast(color, surface, in: appearance)
                    XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(name) on \(surfaceName), \(appearance.rawValue)")
                }
            }
        }
    }

    /// Text on a stage, against its brightest point: the silk's light can sit behind any of it.
    func testStageTextMeetsWCAGAAOnTheBrightestStage() throws {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            for (name, color) in [("ink", Theme.stageInk), ("ink2", Theme.stageInk2), ("alert", Theme.stageAlert)] {
                let ratio = try contrast(color, Theme.stageHigh, in: appearance)
                XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(name) on the stage, \(appearance.rawValue)")
            }
            // The window is a stage too, and all the pages' titles and the sidebar stand on it.
            for (name, color) in [("ink", Theme.stageInk), ("ink2", Theme.stageInk2), ("alert", Theme.stageAlert)] {
                XCTAssertGreaterThanOrEqual(try contrast(color, Theme.windowHigh, in: appearance), 4.5,
                                            "\(name) on the window, \(appearance.rawValue)")
            }
            XCTAssertGreaterThanOrEqual(try contrast(Theme.creamInk, Theme.creamLow, in: appearance), 7, "stage button")
        }
    }

    /// The pill and its cards are always dark, so the shared inks take their dark values there.
    func testPillTextMeetsWCAGAAAtTheBrightEndOfItsFill() throws {
        for (name, color) in [("ink", Theme.ink), ("ink2", Theme.ink2), ("ink3", Theme.ink3),
                              ("signal", Theme.signal), ("danger", Theme.danger)] {
            for fill in [Theme.stageMid, Theme.monoHigh, Theme.ogFill] {
                let ratio = try contrast(color, fill, in: .darkAqua)
                XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(name) on the pill")
            }
        }
        for (name, ink, fill) in [("✓", Theme.monoLow, Theme.monoInk), ("OG's ✓", Theme.ogFill, Theme.signal),
                                  ("key", Theme.ink, Theme.monoKey)] {
            XCTAssertGreaterThanOrEqual(try contrast(ink, fill, in: .darkAqua), 4.5, name)
        }
    }

    /// Three inks are only useful if they look like three steps.
    func testInksStepDownInOrder() throws {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let ink = try contrast(Theme.ink, Theme.sheet, in: appearance)
            let ink2 = try contrast(Theme.ink2, Theme.sheet, in: appearance)
            let ink3 = try contrast(Theme.ink3, Theme.sheet, in: appearance)
            XCTAssertGreaterThan(ink, ink2 + 1, appearance.rawValue)
            XCTAssertGreaterThan(ink2, ink3 + 1, appearance.rawValue)
        }
    }

    private func contrast(_ a: Color, _ b: Color, in name: NSAppearance.Name) throws -> Double {
        let appearance = try XCTUnwrap(NSAppearance(named: name))
        var values: [Double] = []
        appearance.performAsCurrentDrawingAppearance {
            values = [a, b].compactMap { NSColor($0).usingColorSpace(.sRGB) }.map(Self.luminance)
        }
        XCTAssertEqual(values.count, 2, "colours resolve to sRGB")
        let sorted = values.sorted()
        return (try XCTUnwrap(sorted.last) + 0.05) / (try XCTUnwrap(sorted.first) + 0.05)
    }

    nonisolated private static func luminance(_ color: NSColor) -> Double {
        func linear(_ value: CGFloat) -> Double {
            let value = Double(value)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.redComponent) + 0.7152 * linear(color.greenComponent) + 0.0722 * linear(color.blueComponent)
    }
}
