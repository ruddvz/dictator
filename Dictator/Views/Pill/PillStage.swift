import SwiftUI

/// The pill itself: a small stage, and Dictator's logo alive on it. A text cursor stands at the
/// left and three folds of silk leave it, filling the capsule and running off its far edge. The
/// silk opens with the voice, and the voice lights the capsule and its rim. While Dictator writes,
/// light runs back along the silk into the cursor: the voice becoming text.
///
/// One view draws every state behind the pill's controls, so the cursor slides and the silk
/// carries on as the capsule changes size. Nothing is swapped mid-dictation.
struct PillStage: View, Animatable {
    /// Where things stand on the capsule. Every part animates with the pill's own spring.
    struct Layout: Equatable {
        /// The cursor's centre, from the left edge.
        var cursor: CGFloat
        /// Where the silk starts, and how far from the right edge it ends.
        var lead: CGFloat
        var tail: CGFloat = 0
        /// 0: the silk runs off the capsule. 1: it gathers to a point before a clock or a button.
        var gathers: CGFloat = 0
        var cursorOpacity: CGFloat = 1
        /// 0 once the words are typed: the silk is gone, and a wash of sage is left where it stood.
        var silk: CGFloat = 1
        /// How solid the capsule is: a little see-through at rest.
        var solidity: CGFloat = 1
    }

    var layout: Layout
    var level: Float = 0
    var mode: BreathRibbon.Mode
    /// At rest: drawn once, with no clock.
    var isStill = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var voice = VoiceSmoother()
    @State private var clock = Clock()

    typealias Pair = AnimatablePair
    var animatableData: Pair<Pair<Pair<CGFloat, CGFloat>, Pair<CGFloat, CGFloat>>, Pair<Pair<CGFloat, CGFloat>, CGFloat>> {
        get { Pair(Pair(Pair(layout.cursor, layout.lead), Pair(layout.tail, layout.gathers)), Pair(Pair(layout.cursorOpacity, layout.silk), layout.solidity)) }
        set {
            layout = Layout(cursor: newValue.first.first.first, lead: newValue.first.first.second,
                            tail: newValue.first.second.first, gathers: newValue.first.second.second,
                            cursorOpacity: newValue.second.first.first, silk: newValue.second.first.second,
                            solidity: newValue.second.second)
        }
    }

    /// Room around the capsule for the light it gives off; the pill's shadow margin is as wide.
    static let bleed: CGFloat = 8

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: isStill || reduceMotion)) { context in
            let now = context.date.timeIntervalSinceReferenceDate
            Canvas { graphics, size in
                let capsule = CGRect(origin: .zero, size: size).insetBy(dx: Self.bleed, dy: Self.bleed)
                // The voice falls away on its own when speech ends; it is never cut off.
                let energy = isStill ? 0 : voice.advance(to: now)
                draw(in: graphics, capsule: capsule, energy: energy,
                     time: reduceMotion ? nil : clock.advance(to: now, isStill: isStill))
            }
        }
        .padding(-Self.bleed)
        .onChange(of: level) { _, newValue in if mode == .live { voice.hear(newValue) } }
        .onChange(of: mode) { _, newMode in if newMode != .live { voice.settle() } }
        .onAppear { if mode == .live { voice.hear(level) } }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The silk's own time. It stops where it is when the pill comes to rest and carries on from
    /// there, so the folds never jump.
    final class Clock {
        private(set) var shown = PillStage.stillTime
        private var last: TimeInterval?

        func advance(to now: TimeInterval, isStill: Bool) -> TimeInterval {
            if let last, !isStill { shown += max(0, min(0.05, now - last)) }
            last = now
            return shown
        }
    }

    // MARK: Silk

    static let folds = 3
    /// A still moment with the folds well apart, for rest and Reduce Motion.
    nonisolated static let stillTime: TimeInterval = 2

    /// One fold at `u`, 0 at the cursor and 1 at the far end: its two edges, as fractions of the
    /// capsule's height above and below the middle. They bend toward the capsule's edges but never
    /// touch them, however loud the voice.
    static func fold(_ index: Int, at u: Double, energy: Double, mode: BreathRibbon.Mode, time: TimeInterval?,
                     gathers: Double = 0) -> (upper: Double, lower: Double) {
        let t = time ?? stillTime
        let k = Double(index)
        let opening = pow(min(1, u * 2.6), 0.8)
        let closing = pow(min(1, (1 - u) * 3.2), 0.7)
        let open = opening * (1 - gathers * (1 - closing))

        let breath = 0.5 + 0.5 * sin(t * 2 * .pi / BreathRibbon.restLoop + k)
        var half = 0.045 + 0.03 * breath
        var middle = 0.05 * sin(2 * .pi * (0.8 * u - 0.13 * t) + k * 2.2)

        // A quarter of full speech already opens the silk past halfway, so a whisper shows.
        let spoken = pow(min(1, max(0, energy)), 0.45)
        let centre = 0.5 + 0.3 * sin(t * (0.8 + 0.3 * k) + k * 2.1)
        let distance = (u - centre) / (0.24 + 0.07 * k)
        let syllable = 0.62 + 0.38 * sin(t * (6.1 + 1.7 * k) + k * 1.9)
        half += spoken * (0.5 - 0.07 * k) * syllable * (0.3 + 0.7 * exp(-distance * distance))
        middle += spoken * 0.3 * sin(2 * .pi * (0.95 * u - (0.5 + 0.16 * k) * t) + k * 2.1)

        if time != nil, mode == .working || mode == .waiting {
            let away = (u - pulse(index, mode: mode, time: t)) / (mode == .working ? 0.13 : 0.16)
            half += (mode == .working ? 0.4 - 0.06 * k : 0.14) * exp(-away * away)
        }
        // The sheet turns over as it runs, which is what makes it read as cloth.
        let turn = cos(2 * .pi * (0.55 * u - (0.16 + 0.05 * k) * t) + k * 1.4)
        return (soft((middle - half) * open), soft((middle + half * turn) * open))
    }

    /// Where a pulse of light is along the silk: running into the cursor while Dictator writes,
    /// and away from it, slower, while the microphone opens.
    static func pulse(_ index: Int = 0, mode: BreathRibbon.Mode, time: TimeInterval) -> Double {
        let k = Double(index)
        return mode == .working
            ? 1.15 - (time * 0.75 + k * 0.09).truncatingRemainder(dividingBy: 1) * 1.35
            : (time * 0.4 + k * 0.06).truncatingRemainder(dividingBy: 1) * 1.4 - 0.2
    }

    static let reach = 0.46
    private static func soft(_ value: Double) -> Double { reach * tanh(value / reach) }

    // MARK: Cursor

    /// The cursor's height, as a share of the capsule's, and its strength. It stands taller with
    /// the voice, blinks while the microphone opens, and beats as each pulse of light reaches it.
    static func cursor(energy: Double, mode: BreathRibbon.Mode, time: TimeInterval?) -> (height: Double, opacity: Double) {
        let height = 0.45 + 0.14 * pow(min(1, max(0, energy)), 0.6)
        guard let time else { return (height, 1) }
        switch mode {
        case .rest, .live:
            return (height, 1)
        case .waiting:
            return (height, 0.35 + 0.65 * min(1, max(0, 0.5 + 1.6 * sin(time * 2 * .pi / 1.1))))
        case .working:
            let away = pulse(mode: .working, time: time) / 0.12
            return (min(0.6, height + 0.14 * exp(-away * away)), 1)
        }
    }

    // MARK: Drawing

    private func draw(in graphics: GraphicsContext, capsule: CGRect, energy: Double, time: TimeInterval?) {
        guard capsule.width > 0, capsule.height > 0 else { return }
        let outline = Path(roundedRect: capsule, cornerRadius: capsule.height / 2, style: .circular)
        let sage = Theme.heroGlow.flattened(in: graphics.environment)
        let lit = pow(energy, 0.7) * Double(layout.silk)

        // The voice spills a little light past the capsule. Rings, not a blur: they cost nothing.
        if lit > 0.02 {
            for ring in 1...5 {
                let grow = CGFloat(ring) * 1.4
                let edge = Path(roundedRect: capsule.insetBy(dx: -grow, dy: -grow), cornerRadius: capsule.height / 2 + grow,
                                style: .circular)
                graphics.stroke(edge, with: .color(sage.opacity(0.24 * lit * (1 - Double(ring) / 6))), lineWidth: 1.6)
            }
        }

        var stage = graphics
        stage.clip(to: outline)
        stage.fill(outline, with: .linearGradient(
            Gradient(colors: [Theme.pillHigh.opacity(Double(layout.solidity)), Theme.pillLow.opacity(Double(layout.solidity))]),
            startPoint: CGPoint(x: 0, y: capsule.minY), endPoint: CGPoint(x: 0, y: capsule.maxY)))

        // Light from below, brighter with the voice; and the wash the silk leaves when it has gone.
        let glow = CGPoint(x: capsule.minX + capsule.width * 0.55, y: capsule.maxY)
        stage.fill(outline, with: .radialGradient(
            Gradient(colors: [sage.opacity((0.1 + 0.45 * lit) * Double(layout.silk)), sage.opacity(0)]),
            center: glow, startRadius: 0, endRadius: capsule.width * 0.55))
        if layout.silk < 1 {
            stage.fill(outline, with: .linearGradient(
                Gradient(colors: [sage.opacity(0.42 * Double(1 - layout.silk)), sage.opacity(0)]),
                startPoint: CGPoint(x: capsule.minX, y: 0), endPoint: CGPoint(x: capsule.midX, y: 0)))
        }

        drawSilk(in: stage, capsule: capsule, energy: energy, time: time, sage: sage)
        drawCursor(in: stage, capsule: capsule, energy: energy, time: time)

        let rim = Path(roundedRect: capsule.insetBy(dx: 0.25, dy: 0.25), cornerRadius: capsule.height / 2, style: .circular)
        graphics.stroke(rim, with: .linearGradient(
            Gradient(colors: [Theme.creamHigh.opacity(0.34 + 0.3 * lit), Theme.creamHigh.opacity(0.1),
                              sage.opacity(0.14 + 0.5 * lit)]),
            startPoint: CGPoint(x: 0, y: capsule.minY), endPoint: CGPoint(x: 0, y: capsule.maxY)), lineWidth: 0.5)
    }

    /// Threads across a fold: where each lies between its edges, and its width.
    private static let threads: [(across: Double, width: CGFloat)] = [(0, 0.7), (0.28, 0.3), (0.55, 0.3), (0.8, 0.3), (1, 0.45)]

    private func drawSilk(in stage: GraphicsContext, capsule: CGRect, energy: Double, time: TimeInterval?, sage: Color) {
        let start = capsule.minX + layout.lead
        let width = capsule.width - layout.lead - layout.tail
        guard layout.silk > 0.01, width > 4 else { return }
        var light = stage
        light.blendMode = .plusLighter
        light.opacity = Double(layout.silk)
        let gathers = Double(layout.gathers)
        let from = CGPoint(x: start, y: 0), to = CGPoint(x: start + width, y: 0)
        let samples = max(16, Int(width / 3))

        for index in 0..<Self.folds {
            var upper: [CGPoint] = [], lower: [CGPoint] = []
            for step in 0...samples {
                let u = Double(step) / Double(samples)
                let edges = Self.fold(index, at: u, energy: energy, mode: mode, time: time, gathers: gathers)
                let x = start + CGFloat(u) * width
                upper.append(CGPoint(x: x, y: capsule.midY + CGFloat(edges.upper) * capsule.height))
                lower.append(CGPoint(x: x, y: capsule.midY + CGFloat(edges.lower) * capsule.height))
            }
            var sheet = Path()
            BreathRibbon.addSmooth(upper, to: &sheet, startsPath: true)
            BreathRibbon.addSmooth(lower.reversed(), to: &sheet, startsPath: false)
            sheet.closeSubpath()
            let strength = [0.5, 0.36, 0.26][index]
            light.fill(sheet, with: .linearGradient(
                Gradient(stops: [.init(color: Theme.silkPale.opacity(strength), location: 0),
                                 .init(color: sage.opacity(strength), location: 0.4),
                                 .init(color: sage.opacity(strength * (0.75 - 0.25 * gathers)), location: 1)]),
                startPoint: from, endPoint: to))

            let bright = 0.75 - 0.16 * Double(index)
            let thread = GraphicsContext.Shading.linearGradient(
                Gradient(stops: [.init(color: Theme.creamHigh.opacity(bright), location: 0),
                                 .init(color: Theme.silkPale.opacity(bright * 0.8), location: 0.55),
                                 .init(color: Theme.silkPale.opacity(bright * (0.35 - 0.25 * gathers)), location: 1)]),
                startPoint: from, endPoint: to)
            for (across, lineWidth) in Self.threads {
                let points = zip(upper, lower).map { CGPoint(x: $0.x, y: $0.y + ($1.y - $0.y) * CGFloat(across)) }
                var line = Path()
                BreathRibbon.addSmooth(points, to: &line, startsPath: true)
                light.stroke(line, with: thread, lineWidth: lineWidth)
            }
        }
    }

    private func drawCursor(in stage: GraphicsContext, capsule: CGRect, energy: Double, time: TimeInterval?) {
        let (share, blink) = Self.cursor(energy: energy, mode: mode, time: time)
        let opacity = blink * Double(layout.cursorOpacity)
        guard opacity > 0.01 else { return }
        let size = CGSize(width: 1.8 + capsule.height * 0.02, height: capsule.height * CGFloat(share))
        let rect = CGRect(x: capsule.minX + layout.cursor - size.width / 2, y: capsule.midY - size.height / 2,
                          width: size.width, height: size.height)
        for ring in 1...3 {
            let halo = rect.insetBy(dx: -CGFloat(ring), dy: -CGFloat(ring))
            stage.fill(Path(roundedRect: halo, cornerRadius: halo.width / 2),
                       with: .color(Theme.silkPale.opacity(0.07 * opacity)))
        }
        stage.fill(Path(roundedRect: rect, cornerRadius: size.width / 2),
                   with: .linearGradient(Gradient(colors: [Theme.creamHigh.opacity(opacity), Theme.creamLow.opacity(opacity)]),
                                         startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)))
    }
}
