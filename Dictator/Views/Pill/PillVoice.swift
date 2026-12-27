import SwiftUI

/// The voice on the pill, drawn as Dictator's logo come alive: a text cursor, and a band of silk
/// leaving it. The silk swells with speech and lights the pill around it. While Dictator writes, a
/// bead of light runs back along the silk into the cursor: the voice becoming text.
///
/// The band is `BreathRibbon`'s shape with a solid body, so a whisper is as easy to see as before;
/// the threads are detail on top and never carry the level alone.
struct PillVoice: View {
    var level: Float = 0
    var mode: BreathRibbon.Mode
    /// Off while a meeting records: nothing is typed, and the meeting glyph stands in its place.
    var showsCursor = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var voice = VoiceSmoother()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 120, paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            Canvas { graphics, size in
                let energy = mode == .live ? voice.advance(to: time) : 0
                // Reduce Motion: nothing travels, blinks or pulses; the level still shapes the silk.
                Self.draw(in: graphics, size: size, energy: energy, mode: mode, time: reduceMotion ? nil : time,
                          showsCursor: showsCursor)
            }
        }
        .onChange(of: level) { _, newValue in if mode == .live { voice.hear(newValue) } }
        .onChange(of: mode) { _, newMode in if newMode == .rest { voice.settle() } }
        .onAppear { if mode == .live { voice.hear(level) } }
        .accessibilityHidden(true)
    }

    // MARK: Cursor

    static let cursorWidth: CGFloat = 2.5
    static let cursorGap: CGFloat = 3.5
    private static let cursorRest: CGFloat = 13

    /// The cursor's height and strength. It stands taller with the voice, blinks while the
    /// microphone opens, and takes a small beat each time the bead reaches it.
    static func cursor(energy: Double, mode: BreathRibbon.Mode, time: TimeInterval?) -> (height: CGFloat, opacity: Double) {
        switch mode {
        case .rest:
            return (cursorRest, 1)
        case .live:
            return (cursorRest + 4 * pow(min(1, max(0, energy)), 0.6), 1)
        case .waiting:
            guard let time else { return (cursorRest, 1) }
            let blink = min(1, max(0, 0.5 + 1.6 * sin(time * 2 * .pi / 1.1)))
            return (cursorRest, 0.35 + 0.65 * blink)
        case .working:
            guard let time else { return (cursorRest, 1) }
            let distance = (BreathRibbon.bead(mode: .working, time: time) - 1.02) / 0.13
            return (cursorRest + 4 * exp(-distance * distance), 1)
        }
    }

    // MARK: Drawing

    static func draw(in graphics: GraphicsContext, size: CGSize, energy: Double, mode: BreathRibbon.Mode,
                     time: TimeInterval?, showsCursor: Bool) {
        let flow = time ?? 0
        let sage = Theme.heroGlow.flattened(in: graphics.environment)
        let lead = showsCursor ? cursorWidth + cursorGap : 0
        let silk = CGSize(width: size.width - lead, height: size.height * 0.86)
        guard silk.width > 0 else { return }

        if mode == .live {
            // The voice lights the pill. The glow is clear before the edges, so it never shows a box.
            let centre = CGPoint(x: lead + silk.width / 2, y: size.height / 2)
            let glow = sage.opacity(0.42 * pow(energy, 0.6))
            graphics.fill(Path(CGRect(origin: .zero, size: size)),
                          with: .radialGradient(Gradient(colors: [glow, sage.opacity(0)]),
                                                center: centre, startRadius: 0, endRadius: silk.width / 2))
        }

        var band = graphics
        band.translateBy(x: lead, y: (size.height - silk.height) / 2)
        if mode == .working, showsCursor {
            // The bead travels left to right; turned around, it runs into the cursor.
            band.translateBy(x: silk.width, y: 0)
            band.scaleBy(x: -1, y: 1)
        }
        let edges = BreathRibbon.edges(in: silk, energy: energy, mode: mode, time: flow, fill: 0.96)
        let start = CGPoint(x: 0, y: silk.height / 2), end = CGPoint(x: silk.width, y: silk.height / 2)
        let body = mode == .working
            ? Gradient(colors: [sage.opacity(0.5), Theme.silkPale])
            : Gradient(stops: [.init(color: Theme.silkPale, location: 0),
                               .init(color: sage, location: 0.55),
                               .init(color: sage.opacity(0.55), location: 1)])
        band.fill(BreathRibbon.outline(edges), with: .linearGradient(body, startPoint: start, endPoint: end))

        if mode == .live, energy > 0.02 {
            let lit = Theme.creamHigh.opacity(0.8 * min(1, energy * 4))
            let clear = Theme.creamHigh.opacity(0)
            let shading = GraphicsContext.Shading.linearGradient(
                Gradient(stops: [.init(color: clear, location: 0), .init(color: lit, location: 0.25),
                                 .init(color: lit, location: 0.7), .init(color: clear, location: 1)]),
                startPoint: start, endPoint: end)
            for thread in 0..<threads {
                band.stroke(Self.thread(thread, along: edges, time: flow), with: shading, lineWidth: 0.55)
            }
        }

        if showsCursor {
            let (height, opacity) = cursor(energy: energy, mode: mode, time: time)
            let rect = CGRect(x: 0, y: (size.height - height) / 2, width: cursorWidth, height: height)
            graphics.fill(Path(roundedRect: rect, cornerRadius: cursorWidth / 2),
                          with: .linearGradient(Gradient(colors: [Theme.creamHigh.opacity(opacity), Theme.creamLow.opacity(opacity)]),
                                                startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)))
        }
    }

    static let threads = 5

    /// One thread, folding from edge to edge inside the band and never outside it.
    static func thread(_ index: Int, along edges: [(centre: CGPoint, half: CGFloat)], time: TimeInterval) -> Path {
        let across = cos(.pi * Double(index) / Double(threads - 1))
        let count = Double(max(1, edges.count - 1))
        let points = edges.enumerated().map { step, edge in
            CGPoint(x: edge.centre.x,
                    y: edge.centre.y + edge.half * CGFloat(across * cos(2.6 * Double(step) / count - 1.1 * time)))
        }
        var path = Path()
        BreathRibbon.addSmooth(points, to: &path, startsPath: true)
        return path
    }
}
