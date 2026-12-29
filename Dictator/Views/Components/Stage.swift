import AppKit
import SwiftUI

// Dictator's look in one idea: your voice lives on a dark stage, your words live on lit paper.
// A page has at most one stage, for the thing on it that listens or holds the headline figure.
// Everything else is a card on the sheet.

// MARK: - Stage

extension View {
    /// Sets this content on a stage: the dark, lit panel with `backdrop` (the silk) behind it.
    /// Theme colours and controls inside take their dark values in both appearances.
    func stage<Backdrop: View>(highlighted: Bool = false, @ViewBuilder backdrop: () -> Backdrop) -> some View {
        modifier(StageSurface(highlighted: highlighted, backdrop: backdrop()))
    }
}

private struct StageSurface<Backdrop: View>: ViewModifier {
    /// A sage edge, while a file is held over the stage.
    var highlighted: Bool
    var backdrop: Backdrop

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.r1, style: .continuous)
        content
            .foregroundStyle(Theme.stageInk)
            .environment(\.colorScheme, .dark)
            .background {
                ZStack {
                    EllipticalGradient(stops: [.init(color: Theme.stageHigh, location: 0),
                                               .init(color: Theme.stageMid, location: 0.42),
                                               .init(color: Theme.stageLow, location: 1)],
                                       center: UnitPoint(x: 0.82, y: 0.45),
                                       startRadiusFraction: 0, endRadiusFraction: 1.25)
                    backdrop
                }
                .accessibilityHidden(true)
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [Theme.stageEdgeLit, Theme.stageEdge],
                                                  startPoint: .top, endPoint: .center),
                                   lineWidth: Theme.hairlineWidth)
                    .allowsHitTesting(false)
            }
            .overlay {
                shape.strokeBorder(Theme.heroGlow, lineWidth: Theme.selectedStroke)
                    .opacity(highlighted ? 1 : 0)
                    .animation(Theme.fade, value: highlighted)
                    .allowsHitTesting(false)
            }
            .background {
                shape.fill(Theme.stageLow)
                    .shadow(color: Theme.liftNear, radius: 1, y: 1)
                    .shadow(color: Theme.stageShadow, radius: 14, y: 10)
                    .padding(.horizontal, Theme.s1) // so the shadow falls below, not around
            }
    }
}

/// The small line over a stage's headline: a lit dot and what Dictator is doing.
struct StageStatus: View {
    var text: String
    /// Nothing to say yes to yet: the dot goes out.
    var isLit = true

    var body: some View {
        HStack(spacing: Theme.s3) {
            Circle()
                .fill(isLit ? Theme.heroGlow : Theme.stageInk2)
                .frame(width: Theme.dot, height: Theme.dot)
                .background(Circle().fill(Theme.heroGlow.opacity(isLit ? 0.2 : 0)).padding(-Theme.s1))
            Text(text)
                .font(.hkCaption.weight(.medium))
                .foregroundStyle(Theme.stageInk2)
                .lineLimit(1)
                .contentTransition(.opacity)
        }
        .padding(.leading, Theme.s1) // room for the dot's halo
        .accessibilityElement(children: .combine)
    }
}

/// The silk behind a page title: the same threads as the stages, in the accent, dissolving into
/// the sheet. Drawn once and still.
struct PageWash: View {
    var body: some View {
        ZStack {
            RadialGradient(colors: [Theme.washGlow, Theme.washGlow.opacity(0)],
                           center: UnitPoint(x: 0.86, y: -0.08), startRadius: 0, endRadius: Theme.pageWidth / 2)
                .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
            SilkView(pattern: .page, drifts: false)
        }
        .frame(height: Theme.washHeight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Silk

extension EnvironmentValues {
    /// Set only while the README pictures are drawn off screen: the silk is drawn at once, as the
    /// layers don't show there, and the setup card is left out.
    @Entry var isPicture = false
    /// A finished rewrite for Transforms to show in its README picture.
    @Entry var pictureRewrite: String?
}

/// The silk as one still picture, for drawing pages off screen.
private struct SilkPicture: View {
    var pattern: SilkPattern
    @Environment(\.colorScheme) private var scheme

    @MainActor private static var drawn: [(pattern: SilkPattern, size: CGSize, scheme: ColorScheme, image: NSImage)] = []

    var body: some View {
        GeometryReader { geo in
            if let image = Self.image(pattern, size: geo.size, scheme: scheme) {
                Image(nsImage: image).opacity(0.9)
            }
        }
    }

    @MainActor private static func image(_ pattern: SilkPattern, size: CGSize, scheme: ColorScheme) -> NSImage? {
        if let hit = drawn.first(where: { $0.pattern == pattern && $0.size == size && $0.scheme == scheme }) {
            return hit.image
        }
        guard size.width > 1, size.height > 1 else { return nil }
        var image: NSImage?
        NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance {
            image = pattern.still(size: size, scale: 2)
        }
        if let image { drawn.append((pattern, size, scheme, image)) }
        return image
    }
}

/// Draws a `SilkPattern`. Each band is rasterised once per size, off the main thread, into its own
/// layer; Core Animation then lets the bands drift past one another, so the threads shimmer where
/// they cross without the app drawing a single frame. The voice opens and lights the whole drawing.
/// Still with Reduce Motion, and while the window is hidden or the page scrolls.
struct SilkView: View {
    var pattern: SilkPattern
    /// 0…1: how far the voice opens the silk and lights the stage. Never read it from a page's
    /// body: wrap this view in `LiveLevel` inside an `IsolatedHost`.
    var energy: Double = 0
    /// A light runs along the threads: Dictator is opening the microphone or writing.
    var isWorking = false
    var drifts = true

    @State private var windowVisible = true
    @Environment(\.isPicture) private var isPicture

    var body: some View {
        Group {
            if isPicture {
                SilkPicture(pattern: pattern)
            } else {
                SilkLayers(pattern: pattern, energy: energy, isWorking: isWorking, drifts: drifts, paused: !windowVisible)
                    .onWindowVisibilityChange { windowVisible = $0 }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// How the mic level becomes silk: eased up, so a whisper already moves it.
    static func energy(level: Float) -> Double { pow(Double(min(1, max(0, level))), 0.6) }
}

extension SilkPattern {
    /// The whole drawing as one still picture, for a place that can't hold a view (the menu's card).
    @MainActor
    func still(size: CGSize, scale: CGFloat) -> NSImage? {
        let width = Int(size.width * scale), height = Int(size.height * scale)
        let layers = zip(bands, SilkLayerView.components(of: self)).compactMap { band, color in
            SilkLayerView.image(of: band, in: self, color: color, width: width, height: height, scale: Double(scale))
        }
        guard layers.count == bands.count else { return nil }
        return NSImage(size: size, flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            for layer in layers { context.draw(layer, in: rect) }
            return true
        }
    }
}

private struct SilkLayers: NSViewRepresentable {
    var pattern: SilkPattern
    var energy: Double
    var isWorking: Bool
    var drifts: Bool
    var paused: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context: Context) -> SilkLayerView { SilkLayerView(frame: .zero) }

    func updateNSView(_ view: SilkLayerView, context: Context) {
        view.configure(pattern: pattern, energy: energy, isWorking: isWorking,
                       animated: drifts && !reduceMotion, reduceMotion: reduceMotion, paused: paused)
    }
}

final class SilkLayerView: NSView {
    private enum Feel {
        /// Strength of the threads at rest, and at a full voice.
        static let rest: Float = 0.9, full: Float = 1
        /// How much taller the silk opens at a full voice.
        static let swell: CGFloat = 0.34
        /// The light the voice casts on the stage, at its brightest.
        static let bloom: Float = 0.5
        /// Seconds to follow the voice: quick enough for syllables, never a flicker.
        static let follow = 0.16
        /// One pass of the working light, and how much of the width it lights.
        static let sweep = 1.9
        static let sweepWidth: CGFloat = 0.45
        /// The threads dim under the working light, so it reads as light and not as more thread.
        static let dimmed: Float = 0.5
        /// Seconds for one band to drift across and back; each band takes its own time.
        static func drift(_ band: Int) -> (x: Double, y: Double, scale: Double) {
            let k = Double(band)
            return (x: 26 + 9 * k, y: 19 + 7 * k, scale: 22 + 5 * k)
        }
        /// Wait this long after the last resize before drawing again; until then it stretches.
        static let settle = 0.12
        static let scrollRest = 0.3
        /// Threads are finer than a pixel at 2×, so there is nothing to gain past that.
        static let maxScale: CGFloat = 2
    }

    /// Our own root, so pausing it leaves AppKit's layer alone.
    private let root = CALayer()
    /// Scaled by the voice. Holds the bands and nothing else.
    private let silk = CALayer()
    /// The same bands again, seen only through the moving light. Hidden unless working.
    private let lit = CALayer()
    private let light = CAGradientLayer()
    private let bloom = CAGradientLayer()
    private var bands: [CALayer] = []
    private var litBands: [CALayer] = []

    private var pattern: SilkPattern?
    private var energy = -1.0
    private var isWorking = false
    private var animated = false
    private var reduceMotion = false

    private var drawnSize: CGSize = .zero
    private var drawnScale: CGFloat = 0
    /// Bumped for every new drawing, so a slow old one can't replace it.
    private var generation = 0
    private var pendingDraw: DispatchWorkItem?
    private var pendingSpin: Operation?

    /// Spinning the threads is heavy, so views take turns instead of each taking every core.
    private static let spinning: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 2
        queue.qualityOfService = .userInitiated
        return queue
    }()

    /// Paused by the owner, by scrolling, or for being scrolled away. Kept apart so one can't undo another.
    private var ownerPaused = false
    private var scrollPaused = false
    private var paused = false
    private var scrollMonitor: Any?
    private var scrollResume: DispatchWorkItem?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.addSublayer(root)
        bloom.type = .radial
        bloom.startPoint = CGPoint(x: 0.5, y: 0.5)
        bloom.endPoint = CGPoint(x: 1, y: 1)
        bloom.opacity = 0
        light.startPoint = CGPoint(x: 0, y: 0.5)
        light.endPoint = CGPoint(x: 1, y: 0.5)
        light.colors = [NSColor.clear.cgColor, NSColor.black.cgColor, NSColor.clear.cgColor]
        lit.mask = light
        lit.isHidden = true
        root.addSublayer(bloom)
        root.addSublayer(silk)
        root.addSublayer(lit)
    }

    required init?(coder: NSCoder) { nil }

    /// Clicks belong to what stands on the stage.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func configure(pattern: SilkPattern, energy: Double, isWorking: Bool, animated: Bool,
                   reduceMotion: Bool, paused: Bool) {
        self.reduceMotion = reduceMotion
        if pattern != self.pattern {
            self.pattern = pattern
            drawnSize = .zero
            needsLayout = true
        }
        if animated != self.animated {
            self.animated = animated
            drift()
        }
        setEnergy(energy)
        setWorking(isWorking)
        ownerPaused = paused
        updatePause()
    }

    // MARK: Voice

    private func setEnergy(_ value: Double) {
        let value = min(1, max(0, value))
        guard abs(value - energy) > 0.01 else { return }
        energy = value
        CATransaction.begin()
        CATransaction.setAnimationDuration(Feel.follow)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
        // With Reduce Motion the silk brightens with the voice but holds its shape.
        let swell = reduceMotion ? 1 : 1 + Feel.swell * CGFloat(value)
        silk.transform = CATransform3DMakeScale(1, swell, 1)
        lit.transform = silk.transform
        applyLight()
        CATransaction.commit()
    }

    private func applyLight() {
        // With Reduce Motion no light travels, so a steady glow says Dictator is working.
        bloom.opacity = Feel.bloom * Float(max(0, energy, isWorking && reduceMotion ? 0.6 : 0))
        silk.opacity = isWorking && !reduceMotion
            ? Feel.dimmed : Feel.rest + (Feel.full - Feel.rest) * Float(max(0, energy))
    }

    private func setWorking(_ working: Bool) {
        guard working != isWorking else { return }
        isWorking = working
        lit.isHidden = !working || reduceMotion
        applyLight()
        sweep()
    }

    /// The working light travels left to right, over and over.
    private func sweep() {
        light.removeAllAnimations()
        guard isWorking, !reduceMotion, bounds.width > 1 else { return }
        let reach = light.bounds.width / 2
        let travel = CABasicAnimation(keyPath: "position.x")
        travel.fromValue = -reach
        travel.toValue = bounds.width + reach
        travel.duration = Feel.sweep
        travel.repeatCount = .infinity
        travel.isRemovedOnCompletion = false
        travel.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        light.add(travel, forKey: "sweep")
    }

    // MARK: Drawing

    override func layout() {
        super.layout()
        guard bounds.width > 1, bounds.height > 1 else { return }
        place()
        let scale = min(Feel.maxScale, window?.backingScaleFactor ?? Feel.maxScale)
        guard abs(bounds.width - drawnSize.width) > 0.5 || abs(bounds.height - drawnSize.height) > 0.5
                || scale != drawnScale else { return }
        let isFirst = drawnSize == .zero
        drawnSize = bounds.size
        drawnScale = scale
        pendingDraw?.cancel()
        let draw = DispatchWorkItem { [weak self] in self?.draw() }
        pendingDraw = draw
        if isFirst { draw.perform() } else { DispatchQueue.main.asyncAfter(deadline: .now() + Feel.settle, execute: draw) }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsLayout = true
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
    }

    /// Theme colours follow the appearance, so the threads are spun again in the new one.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        if drawnSize != .zero { draw() }
    }

    /// Frames for the current size. The drawing runs past every side, so drifting never shows its end.
    private func place() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        root.frame = bounds
        // Position and bounds, not frame: these two carry the voice's scale.
        for host in [silk, lit] {
            host.bounds = CGRect(origin: .zero, size: bounds.size)
            host.position = CGPoint(x: bounds.midX, y: bounds.midY)
        }
        let whole = CGRect(origin: .zero, size: bounds.size)
            .insetBy(dx: -bounds.width * SilkRaster.overscanX, dy: -bounds.height * SilkRaster.overscanY)
        for band in bands + litBands {
            band.bounds = CGRect(origin: .zero, size: whole.size)
            band.position = CGPoint(x: whole.midX, y: whole.midY)
        }
        let width = bounds.width * Feel.sweepWidth
        light.bounds = CGRect(x: 0, y: 0, width: width, height: bounds.height * 2)
        light.position = CGPoint(x: -width, y: bounds.midY)
        bloom.bounds = CGRect(x: 0, y: 0, width: bounds.width * 0.9, height: bounds.height * 1.8)
        bloom.position = CGPoint(x: bounds.width * 0.76, y: bounds.midY)
        sweep()
    }

    private func draw() {
        guard let pattern, bounds.width > 1, bounds.height > 1 else { return }
        generation += 1
        let current = generation
        let scale = drawnScale
        let width = Int((bounds.width * (1 + 2 * SilkRaster.overscanX) * scale).rounded())
        let height = Int((bounds.height * (1 + 2 * SilkRaster.overscanY) * scale).rounded())
        let colors = resolvedColors(for: pattern)
        // A size that has been replaced is dropped, between threads if it is already being spun.
        pendingSpin?.cancel()
        let spin = BlockOperation()
        spin.addExecutionBlock { [weak self, unowned spin] in
            var images: [CGImage?] = []
            for (band, color) in zip(pattern.bands, colors) {
                guard !spin.isCancelled else { return }
                images.append(Self.image(of: band, in: pattern, color: color, width: width, height: height,
                                         scale: Double(scale)))
            }
            DispatchQueue.main.async { [images] in
                guard let self, self.generation == current else { return }
                self.show(images, scale: scale)
            }
        }
        pendingSpin = spin
        Self.spinning.addOperation(spin)
    }

    /// The pattern's colours as sRGB components, in the appearance being drawn for.
    static func components(of pattern: SilkPattern) -> [[Double]] {
        pattern.bands.map { band in
            let color: Color = switch band.tint {
            case .glow: Theme.heroGlow
            case .mist: Theme.heroMist
            case .pale: Theme.silkPale
            case .signal: Theme.signal
            }
            guard let resolved = NSColor(color).usingColorSpace(.sRGB) else { return [0, 0, 0] }
            return [Double(resolved.redComponent), Double(resolved.greenComponent), Double(resolved.blueComponent)]
        }
    }

    private func resolvedColors(for pattern: SilkPattern) -> [[Double]] {
        var colors: [[Double]] = []
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let glow = NSColor(Theme.heroGlow)
            bloom.colors = [glow.withAlphaComponent(0.8).cgColor, glow.withAlphaComponent(0.25).cgColor,
                            glow.withAlphaComponent(0).cgColor]
            bloom.locations = [0, 0.4, 1]
            colors = Self.components(of: pattern)
        }
        return colors
    }

    nonisolated fileprivate static func image(of band: SilkPattern.Band, in pattern: SilkPattern, color: [Double],
                                          width: Int, height: Int, scale: Double) -> CGImage? {
        let coverage = SilkRaster.coverage(of: band, threads: pattern.threads, fadesDown: pattern.fadesDown,
                                           width: width, height: height, scale: scale)
        guard !coverage.isEmpty, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let bytes = SilkRaster.tinted(coverage, red: color[0], green: color[1], blue: color[2])
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    private func show(_ images: [CGImage?], scale: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let isNew = bands.count != images.count
        if isNew {
            (bands + litBands).forEach { $0.removeFromSuperlayer() }
            bands = images.map { _ in CALayer() }
            litBands = images.map { _ in CALayer() }
            bands.forEach(silk.addSublayer)
            litBands.forEach(lit.addSublayer)
        }
        for (index, image) in images.enumerated() {
            for band in [bands[index], litBands[index]] {
                band.contents = image
                band.contentsScale = scale
            }
        }
        CATransaction.commit()
        guard isNew else { return }
        place()
        drift()
        guard !reduceMotion else { return }
        // The first drawing arrives a moment after the page: let it come up like stage light.
        let rise = CABasicAnimation(keyPath: "opacity")
        rise.fromValue = 0
        rise.duration = 0.45
        rise.timingFunction = CAMediaTimingFunction(name: .easeOut)
        silk.add(rise, forKey: "rise")
    }

    // MARK: Motion

    /// Each band wanders a few points and leans in and out at its own pace. Slow enough that you
    /// notice the light on the threads, not the movement.
    private func drift() {
        for (index, pair) in zip(bands, litBands).enumerated() {
            pair.0.removeAllAnimations()
            pair.1.removeAllAnimations()
            guard animated, bounds.width > 1 else { continue }
            let time = Feel.drift(index)
            let x = bounds.width * SilkRaster.overscanX * 0.8, y = bounds.height * 0.03
            let sign: CGFloat = index.isMultiple(of: 2) ? 1 : -1
            let loops = [wander("transform.translation.x", -x * sign, x * sign, time.x),
                         wander("transform.translation.y", y * sign, -y * sign, time.y),
                         wander("transform.scale.y", 0.94, 1.07, time.scale)]
            for loop in loops {
                pair.0.add(loop, forKey: loop.keyPath)
                pair.1.add(loop, forKey: loop.keyPath)
            }
        }
    }

    private func wander(_ keyPath: String, _ from: CGFloat, _ to: CGFloat, _ duration: Double) -> CABasicAnimation {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = from
        animation.toValue = to
        animation.duration = duration
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.timeOffset = duration * 0.5 // start mid-way, where the drawing is as designed
        return animation
    }

    // MARK: Pausing

    /// While the page scrolls the silk holds still: every scrolled frame would otherwise blend its
    /// moving layers again. It picks up a moment after the last scroll event, and stays still if it
    /// has scrolled out of view.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let scrollMonitor { NSEvent.removeMonitor(scrollMonitor) }
        scrollMonitor = nil
        scrollResume?.cancel()
        scrollPaused = false
        updatePause()
        guard window != nil else { return }
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            self?.scrolled(in: event.window)
            return event
        }
    }

    deinit {
        if let scrollMonitor { NSEvent.removeMonitor(scrollMonitor) }
        scrollResume?.cancel()
        pendingDraw?.cancel()
    }

    private func scrolled(in eventWindow: NSWindow?) {
        guard animated, eventWindow != nil, eventWindow === window else { return }
        if !scrollPaused {
            scrollPaused = true
            updatePause()
        }
        scrollResume?.cancel()
        let resume = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.scrollPaused = false
            self.updatePause(checkVisible: true)
        }
        scrollResume = resume
        DispatchQueue.main.asyncAfter(deadline: .now() + Feel.scrollRest, execute: resume)
    }

    private func updatePause(checkVisible: Bool = false) {
        // Only checked after a scroll, when the layout is settled.
        let hidden = checkVisible && window != nil && visibleRect.isEmpty
        setPaused(ownerPaused || scrollPaused || hidden)
    }

    /// Stops or resumes every loop where it is (Apple QA1673).
    private func setPaused(_ paused: Bool) {
        guard paused != self.paused else { return }
        self.paused = paused
        if paused {
            let now = root.convertTime(CACurrentMediaTime(), from: nil)
            root.speed = 0
            root.timeOffset = now
        } else {
            let pausedAt = root.timeOffset
            root.speed = 1
            root.timeOffset = 0
            root.beginTime = 0
            root.beginTime = root.convertTime(CACurrentMediaTime(), from: nil) - pausedAt
        }
    }
}
