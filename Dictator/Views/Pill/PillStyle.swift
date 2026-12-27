import SwiftUI

/// How the pill looks while you talk. Chosen in Settings, Appearance, or by right-clicking the pill.
/// Every style shares the same controls, places and behaviour; only the drawing changes.
enum PillStyle: String, CaseIterable, Identifiable {
    /// The voice fills the capsule as silk. The default.
    case silk
    /// The capsule itself swells with the voice.
    case contour
    /// The last words heard, written at the cursor.
    case line
    /// Silk without the colour or the glow.
    case mono

    static let storageKey = "pillStyle"
    var id: String { rawValue }

    static func stored(in defaults: UserDefaults = .standard) -> PillStyle {
        defaults.string(forKey: storageKey).flatMap(PillStyle.init) ?? .silk
    }

    var title: String {
        switch self {
        case .silk: "Silk"
        case .contour: "Contour"
        case .line: "Dictated line"
        case .mono: "Black and white"
        }
    }

    var detail: String {
        switch self {
        case .silk: "Your voice fills the bar."
        case .contour: "The bar itself swells as you speak."
        case .line: "Your last words, as you say them. A wider bar."
        case .mono: "Silk with no colour and no glow."
        }
    }

    var palette: PillPalette { self == .mono ? .mono : .sage }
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
    /// Whether the voice lights the capsule and the space around it.
    var glows: Bool

    static let sage = PillPalette(high: Theme.pillHigh, low: Theme.pillLow, cardFill: Theme.pillFill,
                                  glow: Theme.heroGlow, pale: Theme.silkPale,
                                  bright: Theme.creamHigh, brightLow: Theme.creamLow, accent: Theme.signal, glows: true)
    static let mono = PillPalette(high: Theme.monoHigh, low: Theme.monoLow,
                                  cardFill: LinearGradient(colors: [Theme.monoHigh, Theme.monoLow], startPoint: .top, endPoint: .bottom),
                                  glow: Theme.monoGlow, pale: Theme.monoInk,
                                  bright: Theme.monoInk, brightLow: Theme.monoInk, accent: Theme.monoInk, glows: false)
}

extension EnvironmentValues {
    @Entry var pillPalette: PillPalette = .sage
}

// MARK: - Dictated line

/// The last words heard, set in the app's serif and ending at the cursor. Older words fade out to
/// the left. VoiceOver reads the pill's own label, not a sentence that changes with every word.
struct DictatedLine: View {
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
                    .foregroundStyle(Theme.stageInk)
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

/// Settings' cards for the four styles. Each shows the real drawing, still until the pointer is on it.
struct PillStylePicker: View {
    @Binding var selection: PillStyle
    @State private var hovered: PillStyle?

    var body: some View {
        CardGrid(items: PillStyle.allCases, columns: 2) { style in
            SelectableCard(title: style.title, detail: style.detail, isSelected: selection == style,
                           action: { selection = style }) {
                PillStyleSample(style: style, isTalking: hovered == style)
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

    private typealias Metrics = FloatingPillView.Metrics
    /// Narrower than on screen, so it fits a card in the smallest window.
    private static let lineWidth: CGFloat = 196

    var body: some View {
        let hasWords = style == .line
        let width = hasWords ? Self.lineWidth : Metrics.meterOnlyWidth
        let layout = PillStage.Layout.recording(style: style, width: width, hasControls: false, hasTimer: false,
                                                hasWords: hasWords)
        ZStack {
            if hasWords {
                DictatedLine(text: "Your word is law")
                    .padding(.leading, Theme.s3)
                    .padding(.trailing, width - layout.cursor + DictatedLine.gap)
            }
        }
        .frame(width: width, height: Metrics.height)
        .background { PillStage(layout: layout, mode: .live, style: style, isStill: !isTalking, sample: 0.6) }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.s4)
        .background(Theme.well, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
        .accessibilityHidden(true)
    }
}
