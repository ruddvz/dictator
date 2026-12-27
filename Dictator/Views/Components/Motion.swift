import SwiftUI

// Dictator's motion language. Two forms carry the voice, and both move only for a reason:
// - the breath ribbon (`BreathRibbon`) is the pill's: at rest it breathes, while you speak it
//   follows your voice, and while Dictator waits or works a bead runs along it;
// - the silk (`SilkView`) is the hub's: at rest its bands drift, your voice opens and lights
//   them, and while Dictator works a light runs along the threads;
// - every motion stops when the window is hidden and with Reduce Motion (the shape stays).
// Change the feel of the whole app here, not per page.

// MARK: - Tokens

enum Motion {
    /// One entrance for page content: a short rise and fade.
    static var entrance: Animation { Theme.gentle }
    /// How long outgoing content (a page, a settings section) takes to fade, so old and new never
    /// overlap for long. Seconds.
    static let exit: Double = 0.1
    /// How long a confirmation ("Copied", a check) stays before it settles back. Seconds.
    static let confirmHold: Double = 1.4
}

// MARK: - Nudge

/// A short sideways nudge, for a notice that needs a second look (the pill's error card).
/// Runs once when the view appears and again each time `trigger` changes; about a third of a
/// second; still with Reduce Motion.
struct Nudge<Trigger: Equatable>: ViewModifier {
    var trigger: Trigger
    @State private var count = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content
                .onAppear { count += 1 }
                .onChange(of: trigger) { count += 1 }
                .keyframeAnimator(initialValue: 0.0, trigger: count) { view, x in
                view.offset(x: x)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(-5, duration: 0.07)
                    CubicKeyframe(4, duration: 0.08)
                    CubicKeyframe(-2, duration: 0.08)
                    SpringKeyframe(0, duration: 0.14, spring: .snappy)
                }
            }
        }
    }
}

extension View {
    func nudge<Trigger: Equatable>(on trigger: Trigger) -> some View {
        modifier(Nudge(trigger: trigger))
    }
}

// MARK: - Figures

/// A whole number that counts up from zero when it first appears, then rolls to new values.
struct CountingNumber: View {
    var value: Int?
    var delay: Double = 0
    @State private var shown: Int = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(value == nil ? "–" : shown.formatted())
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(shown)))
            .onAppear {
                guard let value else { return }
                if reduceMotion { shown = value; return }
                withAnimation(.spring(response: 0.9, dampingFraction: 0.9).delay(delay)) { shown = value }
            }
            .onChange(of: value) { _, new in
                withAnimation(Theme.gentle) { shown = new ?? 0 }
            }
            .accessibilityLabel(value.map { "\($0)" } ?? "none")
    }
}

// MARK: - Entrances

extension View {
    /// Cells, rows or tiles arriving in a wave: item `index` of `count` fades and rises a beat
    /// after the one before. Only on first appearance, never on data changes; still with
    /// Reduce Motion.
    func waveIn(_ index: Int, of count: Int, shown: Bool) -> some View {
        modifier(WaveIn(index: index, count: count, shown: shown))
    }
}

private struct WaveIn: ViewModifier {
    var index: Int
    var count: Int
    var shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let delay = 0.6 * Double(index) / Double(max(1, count))
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.6)
            .animation(reduceMotion ? nil : Motion.entrance.delay(delay), value: shown)
    }
}
