import Foundation

/// The silk: Dictator's signature drawing. Fine threads run across a band that sways and twists,
/// so they fan out, cross and gather into bright folds, like a voice made visible.
///
/// This file is only the maths and the pixels, with no UI framework, so it can be tested anywhere.
/// `SilkView` turns it into layers. The whole drawing is rasterised once per size: afterwards the
/// app does no work for it, however long the page is open.
struct SilkPattern: Equatable, Sendable {
    /// Which of the theme's colours a band is spun from. `SilkView` resolves them.
    enum Tint: Equatable, Sendable { case glow, mist, pale, signal }

    /// Thread strength at a point across the width. Strength is linear between stops and holds
    /// past the ends.
    struct Stop: Equatable, Sendable {
        var x: Double
        var alpha: Double
    }

    /// One band of threads. Everything is a fraction of the drawing's size, except the angles.
    struct Band: Equatable, Sendable {
        var tint: Tint
        var stops: [Stop]
        /// The middle line, and how far and how fast it sways.
        var centre, sway, swayTurns, swayPhase: Double
        /// Half the band's height, how fast it folds over, and how much each thread lags the last.
        var spread, foldTurns, foldPhase, twist: Double
        /// Thread thickness in points.
        var width: Double

        /// Height of thread `u` (−1 the first, 1 the last) at `x`, both as fractions.
        func y(x: Double, u: Double) -> Double {
            let t = x * 2 * .pi
            return centre + sway * sin(t * swayTurns + swayPhase)
                + u * spread * cos(t * foldTurns + foldPhase + u * twist)
        }

        /// Thread strength at `x`, before the band's own edges soften it.
        func alpha(x: Double) -> Double {
            guard let first = stops.first, let last = stops.last else { return 0 }
            if x <= first.x { return first.alpha }
            for (a, b) in zip(stops, stops.dropFirst()) where x <= b.x {
                return a.alpha + (b.alpha - a.alpha) * (x - a.x) / max(0.0001, b.x - a.x)
            }
            return last.alpha
        }

        /// The outer threads are quieter, so a band has soft edges.
        static func edge(u: Double) -> Double { 1 - pow(abs(u), 3) * 0.75 }
    }

    var threads: Int
    var bands: [Band]
    /// Fades to nothing at the bottom, for a drawing that dissolves into the page.
    var fadesDown = false
}

// MARK: - Patterns

extension SilkPattern {
    private static func stops(_ pairs: (Double, Double)...) -> [Stop] { pairs.map { Stop(x: $0.0, alpha: $0.1) } }

    /// Home's stage: clear behind the words on the left, folding into light on the right.
    static let home = SilkPattern(threads: 72, bands: [
        Band(tint: .mist, stops: stops((0, 0), (0.42, 0), (0.62, 0.16), (0.8, 0.26), (1, 0.12)),
             centre: 0.42, sway: 0.16, swayTurns: 0.55, swayPhase: 2.4,
             spread: 0.42, foldTurns: 0.62, foldPhase: 0.6, twist: 0.9, width: 0.7),
        Band(tint: .glow, stops: stops((0, 0), (0.44, 0), (0.62, 0.34), (0.8, 0.55), (1, 0.18)),
             centre: 0.46, sway: 0.13, swayTurns: 0.7, swayPhase: 3.4,
             spread: 0.30, foldTurns: 0.85, foldPhase: 2.5, twist: 0.7, width: 0.8),
        Band(tint: .pale, stops: stops((0, 0), (0.5, 0), (0.78, 0.75), (1, 0.06)),
             centre: 0.46, sway: 0.10, swayTurns: 0.7, swayPhase: 3.5,
             spread: 0.10, foldTurns: 1.0, foldPhase: 2.6, twist: 0.5, width: 0.7),
    ])

    /// The Insights figure: threads along the top, clear of the number below.
    static let insights = SilkPattern(threads: 64, bands: [
        Band(tint: .mist, stops: stops((0, 0), (0.35, 0.04), (0.75, 0.26), (1, 0.16)),
             centre: 0.27, sway: 0.10, swayTurns: 0.6, swayPhase: 1,
             spread: 0.26, foldTurns: 0.7, foldPhase: 0.2, twist: 0.8, width: 0.7),
        Band(tint: .glow, stops: stops((0, 0), (0.35, 0.12), (0.75, 0.6), (1, 0.4)),
             centre: 0.28, sway: 0.08, swayTurns: 0.8, swayPhase: 2.2,
             spread: 0.17, foldTurns: 0.9, foldPhase: 1.8, twist: 0.7, width: 0.8),
    ])

    /// The Files drop zone: two curtains, open in the middle where the file goes.
    static let files = SilkPattern(threads: 80, bands: [
        Band(tint: .glow, stops: stops((0, 0.55), (0.2, 0.32), (0.33, 0), (0.67, 0), (0.8, 0.32), (1, 0.55)),
             centre: 0.5, sway: 0.05, swayTurns: 0.5, swayPhase: 0,
             spread: 0.46, foldTurns: 0.5, foldPhase: 0, twist: 0.5, width: 0.8),
        Band(tint: .mist, stops: stops((0, 0.3), (0.22, 0.18), (0.33, 0), (0.67, 0), (0.8, 0.2), (1, 0.34)),
             centre: 0.5, sway: 0.08, swayTurns: 1, swayPhase: 1,
             spread: 0.4, foldTurns: 0.5, foldPhase: 0.35, twist: 1, width: 0.7),
    ])

    /// Meeting notes: two bands crossing, one for each side of the conversation.
    static let meetings = SilkPattern(threads: 48, bands: [
        Band(tint: .mist, stops: stops((0, 0), (0.35, 0.12), (0.7, 0.3), (1, 0.05)),
             centre: 0.4, sway: 0.16, swayTurns: 1.1, swayPhase: 1,
             spread: 0.3, foldTurns: 1.3, foldPhase: 0, twist: 0.7, width: 0.7),
        Band(tint: .glow, stops: stops((0, 0), (0.35, 0.2), (0.7, 0.55), (1, 0.08)),
             centre: 0.55, sway: 0.14, swayTurns: 1.2, swayPhase: 2.6,
             spread: 0.28, foldTurns: 1.2, foldPhase: 1.4, twist: 0.7, width: 0.8),
    ])

    /// Across the top of the window, behind the sidebar and every page's title: quiet where the
    /// words are, folding into light at the right. The sheet lies over the lower half on most pages,
    /// so the folds sit high.
    static let window = SilkPattern(threads: 74, bands: [
        Band(tint: .glow, stops: stops((0, 0.10), (0.3, 0.13), (0.6, 0.40), (0.85, 0.55), (1, 0.34)),
             centre: 0.38, sway: 0.15, swayTurns: 0.62, swayPhase: 2.5,
             spread: 0.38, foldTurns: 0.72, foldPhase: 2.3, twist: 0.75, width: 0.75),
        Band(tint: .pale, stops: stops((0, 0), (0.44, 0), (0.68, 0.34), (0.86, 0.60), (1, 0.30)),
             centre: 0.36, sway: 0.12, swayTurns: 0.62, swayPhase: 2.35,
             spread: 0.15, foldTurns: 0.9, foldPhase: 2.0, twist: 0.6, width: 0.7),
        Band(tint: .mist, stops: stops((0, 0.05), (0.5, 0.10), (1, 0.30)),
             centre: 0.28, sway: 0.18, swayTurns: 0.5, swayPhase: 4.2,
             spread: 0.24, foldTurns: 0.66, foldPhase: 0.6, twist: 1, width: 0.7),
    ])

    /// Behind a title that sits on paper: a single band in the accent, dissolving into the sheet.
    static let page = SilkPattern(threads: 44, bands: [
        Band(tint: .signal, stops: stops((0, 0), (0.35, 0), (0.75, 0.30), (1, 0.22)),
             centre: 0.28, sway: 0.14, swayTurns: 0.7, swayPhase: 3,
             spread: 0.34, foldTurns: 0.8, foldPhase: 2.2, twist: 0.8, width: 0.8),
    ], fadesDown: true)
}

// MARK: - Raster

enum SilkRaster {
    /// How far a drawing continues past each side of its frame, as a fraction of it, so it can
    /// drift and swell without showing where it ends.
    static let overscanX = 0.04
    static let overscanY = 0.18

    /// One band's coverage, `width` × `height` pixels from the top row down, 0 clear to 255 solid.
    /// The threads run left to right and never double back, so each one touches a pixel or three
    /// per column and its coverage can be worked out exactly: smoother than stroking a path, and
    /// a full Retina stage takes milliseconds.
    static func coverage(of band: SilkPattern.Band, threads: Int, fadesDown: Bool = false,
                         width: Int, height: Int, scale: Double) -> [UInt8] {
        guard width > 1, height > 1, threads > 1 else { return [] }
        let spanX = 1 + 2 * overscanX, spanY = 1 + 2 * overscanY
        let xs = (0..<width).map { (Double($0) + 0.5) / Double(width) * spanX - overscanX }
        let strength = xs.map { band.alpha(x: min(1, max(0, $0))) }
        // What is left uncovered at each pixel; threads multiply it down as they cross.
        var clear = [Float](repeating: 1, count: width * height)
        clear.withUnsafeMutableBufferPointer { clear in
            for index in 0..<threads {
                let u = Double(index) / Double(threads - 1) * 2 - 1
                let edge = SilkPattern.Band.edge(u: u)
                var next = pixel(band.y(x: xs[0], u: u), height, spanY)
                for column in 0..<width {
                    let y = next
                    if column + 1 < width { next = pixel(band.y(x: xs[column + 1], u: u), height, spanY) }
                    let alpha = strength[column] * edge
                    guard alpha > 0.002 else { continue }
                    let slope = next - y
                    // A slanted thread cuts a taller slice out of a column than a level one.
                    let half = band.width * scale / 2 * (1 + slope * slope).squareRoot()
                    let top = y - half, bottom = y + half
                    let firstRow = max(0, Int(top.rounded(.down))), lastRow = min(height - 1, Int(bottom.rounded(.down)))
                    guard firstRow <= lastRow else { continue }
                    for row in firstRow...lastRow {
                        let covered = min(Double(row + 1), bottom) - max(Double(row), top)
                        guard covered > 0 else { continue }
                        clear[row * width + column] *= Float(1 - alpha * min(1, covered))
                    }
                }
            }
        }
        var result = [UInt8](repeating: 0, count: width * height)
        for row in 0..<height {
            let y = (Double(row) + 0.5) / Double(height) * spanY - overscanY
            let fade = fadesDown ? Float(min(1, max(0, 1 - y))) : 1
            for index in (row * width)..<((row + 1) * width) {
                result[index] = UInt8(min(255, max(0, ((1 - clear[index]) * fade * 255).rounded())))
            }
        }
        return result
    }

    /// `coverage` tinted with one colour, as premultiplied RGBA bytes. Components are 0…1.
    static func tinted(_ coverage: [UInt8], red: Double, green: Double, blue: Double) -> [UInt8] {
        // One row of the multiplication table per channel, so a big image stays quick.
        func table(_ value: Double) -> [UInt8] { (0...255).map { UInt8((Double($0) * min(1, max(0, value))).rounded()) } }
        let r = table(red), g = table(green), b = table(blue)
        var bytes = [UInt8](repeating: 0, count: coverage.count * 4)
        for (index, alpha) in coverage.enumerated() where alpha > 0 {
            bytes[index * 4] = r[Int(alpha)]
            bytes[index * 4 + 1] = g[Int(alpha)]
            bytes[index * 4 + 2] = b[Int(alpha)]
            bytes[index * 4 + 3] = alpha
        }
        return bytes
    }

    private static func pixel(_ y: Double, _ height: Int, _ span: Double) -> Double {
        (y + overscanY) / span * Double(height)
    }
}
