import SwiftUI

/// How the pill looks while you talk. Chosen in Settings, Appearance, or by right-clicking the pill.
/// Every style shares the same controls and behaviour; only the drawing changes. Any of them can
/// also be black and white, which is a setting of its own (`PillPalette`).
enum PillStyle: String, CaseIterable, Identifiable {
    /// The voice fills the capsule as silk. The default.
    case silk
    /// The capsule itself swells with the voice.
    case contour
    /// The last words heard, written at the cursor.
    case line
    /// The first pill: smaller and flat, with the voice as a ribbon between × and ✓.
    case og

    static let storageKey = "pillStyle"
    static let blackAndWhiteKey = "pillBlackAndWhite"
    var id: String { rawValue }

    static func stored(in defaults: UserDefaults = .standard) -> PillStyle {
        defaults.string(forKey: storageKey).flatMap(PillStyle.init) ?? .silk
    }

    /// Black and white was briefly a style of its own, saved as "mono": that was Silk, with this on.
    static func storedBlackAndWhite(in defaults: UserDefaults = .standard) -> Bool {
        if defaults.string(forKey: storageKey) == "mono" {
            defaults.set(PillStyle.silk.rawValue, forKey: storageKey)
            defaults.set(true, forKey: blackAndWhiteKey)
        }
        return defaults.bool(forKey: blackAndWhiteKey)
    }

    var title: String {
        switch self {
        case .silk: "Silk"
        case .contour: "Contour"
        case .line: "Dictated line"
        case .og: "OG"
        }
    }

    var detail: String {
        switch self {
        case .silk: "Your voice fills the bar."
        case .contour: "The bar itself swells as you speak."
        case .line: "Your last words, as you say them. A wider bar."
        case .og: "The original. Smaller and flatter."
        }
    }

    func palette(blackAndWhite: Bool) -> PillPalette {
        switch (self, blackAndWhite) {
        case (.og, false): .og
        case (.og, true): .ogMono
        case (_, false): .sage
        case (_, true): .mono
        }
    }

    var sizes: PillSizes { self == .og ? .og : .stage }
}

/// The colours of the pill, its hints and its cards. Errors keep their red in every style.
struct PillPalette {
    var high: Color
    var low: Color
    var cardFill: LinearGradient
    /// The silk's body, its bright threads, and the cursor.
    var glow: Color
    var pale: Color
    var bright: Color
    var brightLow: Color
    /// Ticks, glyphs and the main button on a card.
    var accent: Color
    /// ✓ and ■: their fill, top to bottom, at rest and under the pointer, and their glyph.
    var button: [Color]
    var buttonHover: [Color]
    var buttonInk: Color
    /// The keys in a hint.
    var key: Color
    var keyEdge: Color
    /// Whether the voice lights the capsule and the space around it.
    var glows: Bool
    /// App icons lose their colour too.
    var isBlackAndWhite: Bool

    static let sage = PillPalette(high: Theme.pillHigh, low: Theme.pillLow, cardFill: Theme.pillFill,
                                  glow: Theme.heroGlow, pale: Theme.silkPale,
                                  bright: Theme.creamHigh, brightLow: Theme.creamLow, accent: Theme.signal,
                                  button: [Theme.creamHigh, Theme.creamLow], buttonHover: [Theme.creamHigh, Theme.creamHigh],
                                  buttonInk: Theme.creamInk, key: Theme.keycap, keyEdge: Theme.keycapEdge,
                                  glows: true, isBlackAndWhite: false)
    static let mono = PillPalette(high: Theme.monoHigh, low: Theme.monoLow, cardFill: fill(Theme.monoHigh, Theme.monoLow),
                                  glow: Theme.monoGlow, pale: Theme.monoInk,
                                  bright: Theme.monoInk, brightLow: Theme.monoInk, accent: Theme.monoInk,
                                  button: [Theme.monoInk, Theme.monoInk], buttonHover: [Theme.monoInk, Theme.monoInk],
                                  buttonInk: Theme.monoLow, key: Theme.monoKey, keyEdge: Theme.monoKeyEdge,
                                  glows: false, isBlackAndWhite: true)
    /// One flat colour, and sage buttons instead of cream.
    static let og: PillPalette = {
        var palette = sage
        palette.high = Theme.ogFill
        palette.low = Theme.ogFill
        palette.cardFill = fill(Theme.ogFill, Theme.ogFill)
        palette.button = [Theme.signal.opacity(0.9), Theme.signal.opacity(0.9)]
        palette.buttonHover = [Theme.signal, Theme.signal]
        palette.buttonInk = Theme.ogFill
        palette.glows = false
        return palette
    }()
    static let ogMono: PillPalette = {
        var palette = mono
        palette.high = Theme.monoLow
        palette.cardFill = fill(Theme.monoLow, Theme.monoLow)
        return palette
    }()

    private static func fill(_ top: Color, _ bottom: Color) -> LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
    }
}

/// The sizes that OG keeps from the first pill, and their values everywhere else. Controls sit
/// concentric inside the capsule, so the space around them is the same on every side.
struct PillSizes: Equatable {
    var height: CGFloat
    var control: CGFloat
    /// The glyphs of ×, and of the meeting button beside the pill.
    var cancelGlyph: CGFloat
    var meetingGlyph: CGFloat
    var idle: CGSize
    var hover: CGSize
    /// × · voice · ✓, and the voice alone while the shortcut is held.
    var recorderWidth: CGFloat
    var meterOnlyWidth: CGFloat
    /// The room for the voice during a meeting.
    var meetingVoice: CGFloat
    /// Beside the words "Typed into Notes".
    var doneMargin: CGFloat

    static let gap: CGFloat = 8
    var inset: CGFloat { (height - control) / 2 }
    /// Meeting glyph · voice · ×, and glyph · voice while the meeting saves. Recording adds the
    /// clock's slot before ■.
    var meetingStartingWidth: CGFloat { inset + control + Self.gap + meetingVoice + Self.gap + control + inset }
    var meetingSavingWidth: CGFloat { inset + control + Self.gap + meetingVoice + Theme.s3 }

    static let stage = PillSizes(height: 36, control: 24, cancelGlyph: 10, meetingGlyph: 12,
                                 idle: CGSize(width: 52, height: 16), hover: CGSize(width: 84, height: 36),
                                 recorderWidth: 152, meterOnlyWidth: 104, meetingVoice: 80,
                                 doneMargin: FloatingPillView.Metrics.cursor - 7)
    static let og = PillSizes(height: 28, control: 20, cancelGlyph: 9, meetingGlyph: 11,
                              idle: CGSize(width: 44, height: 14), hover: CGSize(width: 60, height: 28),
                              recorderWidth: 4 + 20 + gap + OriginalPill.ribbon.width + gap + 20 + 4,
                              meterOnlyWidth: OriginalPill.ribbon.width + 2 * Theme.s3,
                              meetingVoice: OriginalPill.ribbon.width, doneMargin: Theme.s3)
}

extension EnvironmentValues {
    @Entry var pillPalette: PillPalette = .sage
}

// MARK: - OG

/// The parts only the first pill has: its flat body, and the line it rests as.
enum OriginalPill {
    static let ribbon = CGSize(width: 58, height: 18)
    static let restingLine = CGSize(width: 18, height: 2.5)

    /// A flat capsule with a hairline and a shadow. At rest it is a faint, see-through bar.
    struct Shell: View {
        @Environment(\.pillPalette) private var palette
        var isResting: Bool

        var body: some View {
            Capsule().fill(palette.low.opacity(isResting ? 0.6 : 1))
                .overlay(Capsule().strokeBorder(Theme.ink.opacity(isResting ? 0.22 : 0.12), lineWidth: isResting ? 1 : 0.5))
                .shadow(color: .black.opacity(isResting ? 0.15 : 0.32), radius: isResting ? 2 : 6, y: isResting ? 1 : 2)
        }
    }
}

// MARK: - Dictated line

/// The last words heard, set in the app's serif and ending at the cursor. Older words fade out to
/// the left. VoiceOver reads the pill's own label, not a sentence that changes with every word.
struct DictatedLine: View {
    @Environment(\.pillPalette) private var palette
    var text: String

    /// Between the last letter and the cursor's centre.
    static let gap: CGFloat = 8

    /// The end of what was said, on one line. Longer than the pill can show, never the whole dictation.
    static func tail(of text: String, limit: Int = 60) -> String {
        let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard line.count > limit else { return line }
        let end = line.suffix(limit)
        // Start on a whole word, unless the end is one long word.
        guard let space = end.firstIndex(of: " ") else { return String(end) }
        return String(end[end.index(after: space)...])
    }

    var body: some View {
        // The words take no width of their own, so a longer sentence never stretches the pill.
        Color.clear
            .overlay(alignment: .trailing) {
                Text(Self.tail(of: text))
                    .font(.hkQuote)
                    .foregroundStyle(palette.isBlackAndWhite ? Theme.monoInk : Theme.stageInk)
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.opacity)
            }
            .clipped()
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.3)],
                                 startPoint: .leading, endPoint: .trailing))
            .animation(Theme.snappy, value: text)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Choosing one

/// Settings' cards for the four styles, in the colours chosen. Each shows the real drawing, still
/// until the pointer is on it.
struct PillStylePicker: View {
    @Binding var selection: PillStyle
    var blackAndWhite: Bool
    @State private var hovered: PillStyle?

    var body: some View {
        CardGrid(items: PillStyle.allCases, columns: 2) { style in
            SelectableCard(title: style.title, detail: style.detail, isSelected: selection == style,
                           action: { selection = style }) {
                PillStyleSample(style: style, isTalking: hovered == style)
                    .environment(\.pillPalette, style.palette(blackAndWhite: blackAndWhite))
            }
            .onHover { inside in
                if inside { hovered = style } else if hovered == style { hovered = nil }
            }
        }
    }
}

/// The pill in one style as it looks while the key is held, over a plain backdrop. It speaks while
/// `isTalking`.
private struct PillStyleSample: View {
    var style: PillStyle
    var isTalking: Bool

    /// Narrower than on screen, so it fits a card in the smallest window.
    private static let lineWidth: CGFloat = 196
    private static let voice = 0.6

    var body: some View {
        pill
            .environment(\.colorScheme, .dark) // like the pill on screen
            // Every sample stands in the same space, so the cards line up.
            .frame(maxWidth: .infinity, minHeight: PillSizes.stage.height)
            .padding(.vertical, Theme.s4)
            .background(Theme.well, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var pill: some View {
        if style == .og {
            RibbonSample(isTalking: isTalking, voice: Self.voice)
                .frame(width: OriginalPill.ribbon.width, height: OriginalPill.ribbon.height)
                .frame(width: PillSizes.og.meterOnlyWidth, height: PillSizes.og.height)
                .background { OriginalPill.Shell(isResting: false) }
        } else {
            let hasWords = style == .line
            let width = hasWords ? Self.lineWidth : PillSizes.stage.meterOnlyWidth
            let layout = PillStage.Layout.recording(style: style, width: width, hasControls: false, hasTimer: false,
                                                    hasWords: hasWords)
            ZStack {
                if hasWords {
                    DictatedLine(text: "Your word is law")
                        .padding(.leading, Theme.s3)
                        .padding(.trailing, width - layout.cursor + DictatedLine.gap)
                }
            }
            .frame(width: width, height: PillSizes.stage.height)
            .background { PillStage(layout: layout, mode: .live, style: style, isStill: !isTalking, sample: Self.voice) }
        }
    }
}

/// OG's ribbon with a made-up voice, on the same clock as the other samples.
private struct RibbonSample: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var isTalking: Bool
    var voice: Double
    @State private var clock = PillStage.Clock()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: !isTalking || reduceMotion)) { context in
            Canvas { graphics, size in
                let isStill = !isTalking || reduceMotion
                let time = clock.advance(to: context.date.timeIntervalSinceReferenceDate, isStill: isStill)
                BreathRibbon.draw(in: graphics, size: size, energy: isStill ? voice : voice * PillStage.syllables(at: time),
                                  mode: .live, time: time, tint: Theme.ink)
            }
        }
    }
}
