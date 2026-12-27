import SwiftUI

/// The numbers behind Dictator's mark: a D made of a text cursor and a voice. `Scripts/brand/mark.mjs`
/// draws the icon, the menu bar glyph and the logo files with the same ones; change both together.
///
/// The mark is 1 tall, y runs down, and (0, 0) is the middle of the cursor's right edge.
enum MarkGeometry {
    static let stem = 0.125, gap = 0.05, reach = 0.735, inset = 0.012, round = 0.78, tip = 0.035
    /// How thick the bowl is at its middle: idle, and while Dictator listens.
    static let rest = 0.40, live = 0.58
    static let width = stem + gap + reach

    /// A point on the bowl. `s` runs from the inner edge (0) to the outer one (1), `angle` from the
    /// top tip (-π/2) to the bottom one (π/2).
    static func bowl(_ s: Double, _ angle: Double, thickness: Double) -> (x: Double, y: Double) {
        let c = max(0, cos(angle))
        let outer = reach * pow(c, round)
        let thick = min(outer, tip + (thickness - tip) * pow(c, 1.2)) * pow(c, 0.35)
        return (gap + outer - thick * (1 - s), (0.5 - inset) * sin(angle))
    }
}

/// Dictator's mark in two colours: the cursor in ink, the voice in sage. While Dictator listens the
/// bowl fills towards the cursor. Size it by its height; the menu bar uses the template image instead.
struct DictatorMark: View {
    var height: CGFloat
    var live = false
    var cursor: Color = Theme.ink
    var voice: Color = Theme.signal

    var body: some View {
        ZStack {
            MarkCursor().fill(cursor)
            MarkBowl(thickness: live ? MarkGeometry.live : MarkGeometry.rest).fill(voice)
        }
        .frame(width: height * MarkGeometry.width, height: height)
        .animation(Theme.gentle, value: live)
        .accessibilityHidden(true)
    }
}

private struct MarkCursor: Shape {
    func path(in rect: CGRect) -> Path {
        let width = rect.height * MarkGeometry.stem
        return Path(roundedRect: CGRect(x: rect.minX, y: rect.minY, width: width, height: rect.height),
                    cornerRadius: width / 2)
    }
}

private struct MarkBowl: Shape {
    var thickness: Double

    var animatableData: Double {
        get { thickness }
        set { thickness = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let steps = 64
        let origin = CGPoint(x: rect.minX + rect.height * MarkGeometry.stem, y: rect.midY)
        func point(_ s: Double, _ step: Int) -> CGPoint {
            let p = MarkGeometry.bowl(s, .pi * (Double(step) / Double(steps) - 0.5), thickness: thickness)
            return CGPoint(x: origin.x + p.x * rect.height, y: origin.y + p.y * rect.height)
        }
        var path = Path()
        path.move(to: point(1, 0))
        for step in 1...steps { path.addLine(to: point(1, step)) }
        for step in stride(from: steps, through: 0, by: -1) { path.addLine(to: point(0, step)) }
        path.closeSubpath()
        return path
    }
}
