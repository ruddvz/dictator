import AppKit

/// The menu bar icon: Dictator's mark in one colour, drawn from the logo's own geometry, with a
/// shape for each state. A menu bar image can't carry colour, so every state differs in form:
///
/// - **Ready:** the mark.
/// - **Listening:** the voice swells towards the cursor as you speak.
/// - **Opening, writing:** the voice is faint, on its way to the cursor.
/// - **Meeting:** a record dot inside the D.
/// - **Paused:** the whole mark is faint.
/// - **Needs a fix:** the cursor becomes an exclamation mark.
@MainActor
enum MenuBarIcon {
    /// How many sizes the voice has. Few enough that the menu bar redraws a handful of times a
    /// second, however often the level changes.
    nonisolated static let steps = 5

    private struct Key: Hashable { var state: MenuBarState; var step: Int }
    private static var cache: [Key: NSImage] = [:]

    static func image(_ state: MenuBarState, step: Int = 0) -> NSImage {
        let key = Key(state: state, step: state == .listening ? min(steps - 1, max(0, step)) : 0)
        if let image = cache[key] { return image }
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
            draw(shape(key.state, step: key.step))
            return true
        }
        image.isTemplate = true
        cache[key] = image
        return image
    }

    /// The voice's step for a mic level from 0 to 1. A whisper already moves it.
    nonisolated static func step(level: Float) -> Int {
        min(steps - 1, Int(pow(Double(min(1, max(0, level))), 0.6) * Double(steps)))
    }

    // MARK: Shape

    struct Shape: Equatable, Sendable {
        /// Thickness of the voice at its middle, in mark heights.
        var bowl: Double
        var bowlAlpha = 1.0
        var cursorAlpha = 1.0
        var hasDot = false
        var isExclamation = false
    }

    nonisolated static func shape(_ state: MenuBarState, step: Int = 0) -> Shape {
        switch state {
        case .ready: Shape(bowl: MarkGeometry.rest)
        case .listening: Shape(bowl: MarkGeometry.rest + 0.06 + 0.045 * Double(step))
        case .opening, .writing, .savingMeeting: Shape(bowl: MarkGeometry.rest, bowlAlpha: faint)
        case .meeting: Shape(bowl: 0.3, hasDot: true)
        case .paused: Shape(bowl: MarkGeometry.rest, bowlAlpha: faint, cursorAlpha: faint)
        case .attention: Shape(bowl: MarkGeometry.rest, isExclamation: true)
        }
    }

    nonisolated static let faint = 0.4
    /// The square the icon sits in, and the mark's height in it.
    nonisolated static let side = 18.0, height = 14.5

    // MARK: Drawing

    nonisolated private static func draw(_ shape: Shape) {
        let stem = MarkGeometry.stem * height
        let left = (side - MarkGeometry.width * height) / 2, top = (side - height) / 2
        let right = left + stem, middle = side / 2

        NSColor.black.withAlphaComponent(shape.cursorAlpha).setFill()
        if shape.isExclamation {
            // The dot is a little wider than the stroke, or it would read as a broken line.
            let dot = stem * 1.25
            pill(x: left, y: top, width: stem, height: height - dot - 1.6)
            pill(x: left - (dot - stem) / 2, y: top + height - dot, width: dot, height: dot)
        } else {
            pill(x: left, y: top, width: stem, height: height)
        }

        let steps = 48
        func point(_ s: Double, _ index: Int) -> NSPoint {
            let p = MarkGeometry.bowl(s, .pi * (Double(index) / Double(steps) - 0.5), thickness: shape.bowl)
            return NSPoint(x: right + p.x * height, y: middle + p.y * height)
        }
        let bowl = NSBezierPath()
        bowl.move(to: point(1, 0))
        for index in 1...steps { bowl.line(to: point(1, index)) }
        for index in stride(from: steps, through: 0, by: -1) { bowl.line(to: point(0, index)) }
        bowl.close()
        NSColor.black.withAlphaComponent(shape.bowlAlpha).setFill()
        bowl.fill()

        if shape.hasDot {
            // In the middle of the space between the cursor and the voice.
            let inner = MarkGeometry.bowl(0, 0, thickness: shape.bowl).x * height
            let dot = dotSize
            pill(x: right + (inner - dot) / 2, y: middle - dot / 2, width: dot, height: dot)
        }
    }

    nonisolated static let dotSize = 3.4

    nonisolated private static func pill(x: Double, y: Double, width: Double, height: Double) {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: width, height: height),
                     xRadius: width / 2, yRadius: width / 2).fill()
    }
}
