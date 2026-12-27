import AppKit
import SwiftUI

// MARK: - Voice smoothing

/// Turns mic levels into a calm 0…1 voice, one step per frame. A class, so a `Canvas` can advance
/// it while drawing without re-rendering its view.
final class VoiceSmoother {
    private var envelope = SpeechEnvelope()
    private var target = 0.0
    private var value = 0.0
    private var lastFrame: TimeInterval?

    func hear(_ level: Float, at time: TimeInterval = Date.timeIntervalSinceReferenceDate) {
        target = Double(envelope.amount(for: level, at: time))
    }

    func settle() { target = 0 }

    /// Eases toward the latest level: quick to rise with a syllable, slower to fall.
    func advance(to time: TimeInterval) -> Double {
        let dt = max(0, min(0.05, time - (lastFrame ?? time)))
        lastFrame = time
        value += (target - value) * min(1, (target > value ? 20 : 8) * dt)
        return value
    }
}

// MARK: - Breath ribbon

/// Dictator's voice form: one ribbon that rests as a thin breathing line and swells with speech.
/// Not bouncing bars: Dictator also hears whispered and mouthed speech, so the form has to show
/// "heard" clearly at whisper level. Thickness follows √-ish speech, so a whisper already opens
/// the line. Used in the hub's toolbar and onboarding; the pill dresses the same shape as silk
/// (`PillVoice`), and the hub's stages use the full silk (`SilkView`).
struct BreathRibbon: View {
    enum Mode: Equatable { case rest, live, waiting, working }

    var level: Float = 0
    var mode: Mode
    var tint: Color = Theme.signal
    /// Upper frame rate. 120 follows syllables smoothly on ProMotion displays; ambient uses run slower.
    var frameRate: Double = 120
    /// Stops the clock, for example while the window is hidden.
    var paused = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var voice = VoiceSmoother()

    /// One resting breath, in seconds; the resting ribbon repeats exactly after it.
    static let restLoop: TimeInterval = 5

    /// Half-thickness of the resting line, as a fraction of half the view's height.
    static let restThickness = 0.14

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / frameRate, paused: paused || reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            Canvas { graphics, size in
                let energy = mode == .live ? voice.advance(to: time) : 0
                // Reduce Motion: nothing travels or pulses; the live voice level still shapes the line.
                let flow = reduceMotion ? 0 : time
                let fade = reduceMotion ? 0.78 : 1
                Self.draw(in: graphics, size: size, energy: energy, mode: mode, time: flow, tint: tint, opacity: fade)
            }
        }
        .onChange(of: level) { _, newValue in
            if mode == .live { voice.hear(newValue) }
        }
        .onChange(of: mode) { _, newMode in
            if newMode == .rest { voice.settle() }
        }
        // Already live when it appears (Home opened mid-dictation): start from the current level.
        .onAppear {
            if mode == .live { voice.hear(level) }
        }
        .accessibilityHidden(true)
    }

    // MARK: Shape

    /// Half-thickness at `x` (0…1 along the ribbon) as a fraction of half the height, 0…1.
    /// `energy` is 0…1 from `SpeechEnvelope`, already eased.
    static func thickness(at x: Double, energy: Double, mode: Mode, time: TimeInterval) -> Double {
        let taper = pow(max(0, sin(.pi * x)), 0.9)
        // One slow breath every 5 s, with a faint ripple along the line.
        let breath = 0.5 + 0.5 * sin(time * 2 * .pi / restLoop)
        let ripple = 0.5 + 0.5 * sin(x * 7 - time * 2 * .pi / restLoop)
        let resting = taper * restThickness * (0.55 + 0.45 * breath) * (0.85 + 0.3 * ripple)
        switch mode {
        case .rest:
            return resting
        case .live:
            // Whisper boost: a quarter of full speech already opens the ribbon past halfway.
            let spoken = pow(min(1, max(0, energy)), 0.45)
            var lobes = 0.0
            for k in 0..<3 {
                let kd = Double(k)
                let centre = 0.5 + 0.26 * sin(time * (0.9 + 0.37 * kd) + kd * 2.1)
                let width = 0.15 + 0.05 * kd
                let pulse = 0.72 + 0.28 * sin(time * (5.3 + 1.9 * kd) + kd)
                let distance = (x - centre) / width
                lobes += (1 - 0.25 * kd) * pulse * exp(-distance * distance)
            }
            return min(1, resting + (1 - restThickness) * spoken * min(1, 0.85 * lobes) * taper)
        case .waiting, .working:
            // A bead of breath travels along the line: slower while waiting, brisker while working.
            let distance = (x - bead(mode: mode, time: time)) / 0.12
            return resting + (mode == .waiting ? 0.25 : 0.45) * exp(-distance * distance) * taper
        }
    }

    /// Where the travelling bead is, 0 at the start of the line and 1 at its end; it runs a little past both.
    static func bead(mode: Mode, time: TimeInterval) -> Double {
        (time * (mode == .waiting ? 0.35 : 0.8)).truncatingRemainder(dividingBy: 1) * 1.4 - 0.2
    }

    /// Vertical drift of the ribbon's centre at `x`, as a fraction of half the height.
    static func spine(at x: Double, energy: Double, time: TimeInterval) -> Double {
        let taper = sin(.pi * max(0, min(1, x)))
        return (0.02 + 0.1 * pow(min(1, max(0, energy)), 0.6)) * sin(2 * .pi * (1.1 * x - 0.4 * time)) * taper
    }

    /// Thickness at `count` evenly spaced points; for tests and anything that samples the form.
    static func profile(count: Int, energy: Double, mode: Mode, time: TimeInterval) -> [Double] {
        (0..<count).map { thickness(at: Double($0) / Double(max(1, count - 1)), energy: energy, mode: mode, time: time) }
    }

    static func draw(in graphics: GraphicsContext, size: CGSize, energy: Double, mode: Mode,
                     time: TimeInterval, tint: Color, opacity: Double = 1) {
        let tint = tint.flattened(in: graphics.environment)
        let midY = size.height / 2
        let fill = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [tint.opacity(0.45 * opacity), tint.opacity(opacity), tint.opacity(0.45 * opacity)]),
            startPoint: CGPoint(x: 0, y: midY), endPoint: CGPoint(x: size.width, y: midY))
        if mode == .live || mode == .working {
            // A soft halo around the ribbon, brighter with the voice, so quiet speech still glows.
            let halo = 0.1 + 0.2 * energy
            graphics.fill(path(in: size, energy: energy, mode: mode, time: time, spread: 1.8),
                          with: .color(tint.opacity(halo * opacity)))
        }
        graphics.fill(path(in: size, energy: energy, mode: mode, time: time), with: fill)
    }

    /// The ribbon sampled along its length: its centre line, and how far each edge is from it.
    /// `spread` scales the thickness, for the halo; `fill` is how much of the height a full voice takes.
    static func edges(in size: CGSize, energy: Double, mode: Mode, time: TimeInterval,
                      spread: Double = 1, fill: CGFloat = 0.86) -> [(centre: CGPoint, half: CGFloat)] {
        let samples = max(16, Int(size.width / 3))
        let half = size.height / 2
        return (0...samples).map { index in
            let x = Double(index) / Double(samples)
            let centre = half + CGFloat(spine(at: x, energy: energy, time: time)) * half
            let taper = CGFloat(sqrt(max(0, sin(.pi * x))))
            let body = CGFloat(min(1, thickness(at: x, energy: energy, mode: mode, time: time) * spread)) * half * fill
            return (CGPoint(x: CGFloat(x) * size.width, y: centre), min(half, max(0.75 * taper, body)))
        }
    }

    /// The ribbon's outline: along the top edge, back along the bottom, smoothed between samples.
    static func path(in size: CGSize, energy: Double, mode: Mode, time: TimeInterval,
                     spread: Double = 1) -> Path {
        outline(edges(in: size, energy: energy, mode: mode, time: time, spread: spread))
    }

    static func outline(_ edges: [(centre: CGPoint, half: CGFloat)]) -> Path {
        let top = edges.map { CGPoint(x: $0.centre.x, y: $0.centre.y - $0.half) }
        let bottom = edges.map { CGPoint(x: $0.centre.x, y: $0.centre.y + $0.half) }
        var path = Path()
        addSmooth(top, to: &path, startsPath: true)
        addSmooth(bottom.reversed(), to: &path, startsPath: false)
        path.closeSubpath()
        return path
    }

    /// Quadratic segments through the midpoints of `points`, so samples join without corners.
    static func addSmooth(_ points: [CGPoint], to path: inout Path, startsPath: Bool) {
        guard let first = points.first, points.count > 2 else { return }
        if startsPath { path.move(to: first) } else { path.addLine(to: first) }
        for index in 1..<(points.count - 1) {
            let next = points[index + 1]
            let mid = CGPoint(x: (points[index].x + next.x) / 2, y: (points[index].y + next.y) / 2)
            path.addQuadCurve(to: mid, control: points[index])
        }
        path.addLine(to: points[points.count - 1])
    }
}

extension Color {
    /// This colour fixed to its value in `environment`, so drawing it needs no further lookups.
    func flattened(in environment: EnvironmentValues) -> Color {
        Color(resolve(in: environment))
    }
}

// MARK: - Isolated hosting

/// Hosts `content` in its own `NSHostingView`, so a view that redraws every frame updates only
/// its own small view graph instead of laying out the whole window each time.
struct IsolatedHost<Content: View>: NSViewRepresentable {
    var content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    func makeNSView(context: Context) -> NSHostingView<Content> {
        let view = NSHostingView(rootView: content)
        view.sizingOptions = [] // sized by the parent; no constraint passes from inside
        return view
    }

    func updateNSView(_ nsView: NSHostingView<Content>, context: Context) { nsView.rootView = content }
}

// MARK: - Window visibility

extension View {
    /// Calls `action` with whether the hosting window can be seen (on screen, not minimised or
    /// fully covered), so ambient motion can stop when nobody can see it.
    func onWindowVisibilityChange(_ action: @escaping (Bool) -> Void) -> some View {
        background(WindowVisibilityReader(onChange: action).frame(width: 0, height: 0))
    }
}

private struct WindowVisibilityReader: NSViewRepresentable {
    var onChange: (Bool) -> Void

    func makeNSView(context: Context) -> ReaderView { ReaderView(onChange: onChange) }

    func updateNSView(_ nsView: ReaderView, context: Context) { nsView.onChange = onChange }

    final class ReaderView: NSView {
        var onChange: (Bool) -> Void
        private var observers: [NSObjectProtocol] = []
        private var lastReported: Bool?

        init(onChange: @escaping (Bool) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            if let window {
                let names: [Notification.Name] = [NSWindow.didChangeOcclusionStateNotification,
                                                   NSWindow.didMiniaturizeNotification,
                                                   NSWindow.didDeminiaturizeNotification,
                                                   NSWindow.willCloseNotification]
                observers = names.map { name in
                    NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] note in
                        if note.name == NSWindow.willCloseNotification {
                            self?.reportClosed()
                        } else {
                            self?.report()
                        }
                    }
                }
            }
            report()
        }

        private func reportClosed() {
            guard lastReported != false else { return }
            lastReported = false
            DispatchQueue.main.async { [onChange] in onChange(false) }
        }

        private func report() {
            let visible = window.map { $0.occlusionState.contains(.visible) && !$0.isMiniaturized } ?? false
            guard visible != lastReported else { return }
            lastReported = visible
            DispatchQueue.main.async { [onChange] in onChange(visible) }
        }

        deinit { observers.forEach(NotificationCenter.default.removeObserver) }
    }
}

// MARK: - Live level

/// Reads the mic level inside its own body, so only this small view redraws with the voice
/// (about 47 times a second) and not the page, window or pill around it. Takes the
/// `AudioService` directly so it also works inside an `IsolatedHost`, which has no environment.
struct LiveLevel<Content: View>: View {
    let audio: AudioService
    @ViewBuilder var content: (Float) -> Content

    init(_ audio: AudioService, @ViewBuilder content: @escaping (Float) -> Content) {
        self.audio = audio
        self.content = content
    }

    var body: some View { content(audio.level) }
}
