import AppKit
import SwiftUI

// MARK: - Tokens

/// Dictator's design system, "Silk": your voice lives on a dark stage, your words live on lit
/// paper. Codes in comments match docs/DESIGN_SYSTEM.md.
enum Theme {
    // MARK: Spacing (S0–S8, a 4-pt grid; S0 is the 2-pt nudge for hairline-thin gaps)
    static let s0: CGFloat = 2
    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s5: CGFloat = 24
    static let s6: CGFloat = 32
    static let s7: CGFloat = 48
    static let s8: CGFloat = 64

    // MARK: Layout roles (what the spacing steps are for, so every page uses the same ones)
    static let pageGutter: CGFloat = 44      // words on the sheet ↔ its sides; the band's words share it
    static let pageTop: CGFloat = 40         // sheet top → title, on a page that keeps its title on paper (the lab)
    static let sheetTop: CGFloat = 34        // sheet top → the first line on it
    static let bandFoot: CGFloat = 30        // the band's words ↔ the sheet's edge
    static let splitGap: CGFloat = 52        // two columns side by side on the sheet
    static let pageBottom = s6
    static let headerGap = s6                // page header → first section
    static let sectionGap = s5               // between sections on a page
    static let sectionTitleGap = s3          // section title → its content
    static let titleGap = s2                 // title → subtitle, in page headers and sections
    static let stackGap = s3                 // items inside a card or section
    static let gridGap = s4                  // gutter between cards in a grid, both ways
    static let cardPadding = s4              // inside a card or option card
    static let cardPaddingL = s5             // roomy cards: insights, banners, sheets
    static let stagePadding: CGFloat = 36    // words on a stage ↔ its edge
    static let rowPaddingV = s4              // settings rows and group rows
    static let rowPaddingH = s4              // list and group rows' side inset
    static let controlGap = s2               // between buttons in a row
    static let iconGap = s2                  // glyph ↔ label
    static let figureGap: CGFloat = 6        // figure ↔ its unit label, title ↔ hero line

    static let leading: CGFloat = 3          // extra line spacing for reading text and transcripts
    static let readingLeading: CGFloat = 6   // and for the serif record

    // MARK: Radii (R1 sheet, R2 card, R3 inner/row, R4 small, RC control; pills use Capsule)
    static let sheetRadius: CGFloat = 20     // the sheet's two top corners
    static let r1: CGFloat = 18              // a stage of its own: setup, About, the profile card
    static let r2: CGFloat = 14
    static let r3: CGFloat = 8
    static let r4: CGFloat = 4
    static let controlRadius: CGFloat = 10
    static let stageControlRadius: CGFloat = 12 // the larger button on a stage
    /// Concentric corner for something inset `padding` inside a shape of radius `outer`,
    /// never tighter than R4.
    static func inner(_ outer: CGFloat, padding: CGFloat) -> CGFloat { max(r4, outer - padding) }

    // MARK: Strokes
    static let hairlineWidth: CGFloat = 1
    static let selectedStroke: CGFloat = 1.5 // selected cards, focused fields
    static let ruleWidth: CGFloat = 2        // underlines, quote rules, accent bars
    static let dash: [CGFloat] = [6, 4]      // dashed drop zones and "add" tiles

    // MARK: Control heights (H)
    static let controlHeight: CGFloat = 36   // buttons, menus, fields (macOS large)
    static let stageButton: CGFloat = 40     // the one button on a stage
    static let fieldHeight: CGFloat = 32     // inline search fields, icon buttons
    static let chipHeight: CGFloat = 24      // chips, compact menus
    static let toolbarButton: CGFloat = 28   // toolbar icon controls (Wispr's size)
    static let sidebarRow: CGFloat = 36
    static let listRow: CGFloat = 52         // minimum list row
    static let rowMinHeight: CGFloat = 64    // settings row: label + description + control
    static let optionCardHeight: CGFloat = 136 // selectable option cards (Style, Transforms)
    static let editorShort: CGFloat = 72     // inline editors: minimum heights…
    static let editorTall: CGFloat = 220
    static let editorShortMax: CGFloat = 120 // …and the heights they stop growing at
    static let textEditorInset: CGFloat = 5  // NSTextView's own line-fragment padding, matched by placeholders
    static let silkHeight: CGFloat = 330     // the silk across the top of the window; the sheet covers what it doesn't need
    static let bandShort: CGFloat = 168      // window top → sheet, on a page that opens with a title…
    static let bandHome: CGFloat = 304       // …with Home's line…
    static let bandInsights: CGFloat = 300   // …with the word count…
    static let bandFiles: CGFloat = 330      // …with the drop zone…
    static let bandRecording: CGFloat = 232  // …and with the meeting clock
    static let bandShare: CGFloat = 0.42     // the most of a short window a band may take
    static let headline: CGFloat = 78        // type size of Home's line; it steps down to fit
    static let yearHeight: CGFloat = 176     // the year drawn as one voice
    static let shareBar: CGFloat = 20        // the bar that splits your words by app
    static let cursorBar = CGSize(width: 3, height: 20) // the lit cursor beside the page you are on
    static let shadowRoom = s3               // space a scroll view leaves its cards' shadows
    static let washHeight: CGFloat = 260     // the silk behind a page title
    static let meterWidth: CGFloat = 120     // inline level meters
    static let valueWidth: CGFloat = 48      // numeric readouts beside sliders and bars
    static let progressHeight: CGFloat = 4   // thin progress tracks
    static let dot: CGFloat = 8              // status dots
    static let toolbarHeight: CGFloat = 46   // window-control strip above the sheet (Flow: sheet ~46 pt down)
    static let titlebarHeight: CGFloat = 42  // traffic lights and toolbar icons centre 21 pt down, as in Flow
    static let trafficLightClearance: CGFloat = 85 // toolbar's first control, clear of the window buttons
    static let listMaxHeight: CGFloat = 320  // scrolling lists inside sheets

    // MARK: Icons (I)
    static let iconXS: CGFloat = 12          // chevrons, tiny checks
    static let iconS: CGFloat = 14           // chips, meta lines
    static let iconM: CGFloat = 16           // buttons, inline
    static let iconL: CGFloat = 18           // sidebar, nav, cards
    static let iconXL: CGFloat = 28          // empty states, feature tiles
    static let brandMark: CGFloat = 22       // the mark beside the wordmark
    static let iconColumn: CGFloat = 20      // fixed slot so labels beside icons line up
    static let iconTile: CGFloat = 32        // tinted square behind a notice glyph
    static let appTileSmall: CGFloat = 20    // the app a dictation went into, beside its line
    static let emptyTile: CGFloat = 56       // the lifted tile an empty state's glyph sits on

    // MARK: Widths (W)
    static let pageWidth: CGFloat = 1040
    static let homeWidth: CGFloat = 1040     // Shared maximum width for every hub page
    static let sideColumn: CGFloat = 280     // side card beside a home-width column
    static let railWidth: CGFloat = 270      // a list down the sheet's left side: transforms, minutes
    static let recordColumn: CGFloat = 190   // Home's figures, down the sheet's right side
    static let timeMargin: CGFloat = 62      // times and dates hung in the margin beside a record
    static let narrowWindow: CGFloat = 1140  // below this, side columns fold into the page
    static let windowSize = CGSize(width: 1240, height: 860) // the first time it opens
    static let sidebarWidth: CGFloat = 216
    static let sidebarCollapsedWidth: CGFloat = 68
    static let settingsNavWidth: CGFloat = 160
    static let menuWidth: CGFloat = 196
    static let menuWidthCompact: CGFloat = 160 // menus that share a line with a field
    static let shortSidebarHeight: CGFloat = 720 // below this the setup card shows only the next step
    static let buttonMinWidth: CGFloat = 96  // trailing buttons in a settings column
    static let detailWidth: CGFloat = 440    // settings-row label + detail column
    static let readingWidth: CGFloat = 560   // subtitles and paragraphs
    static let noteWidth: CGFloat = 384      // centred empty-state messages
    static let sheetWidth: CGFloat = 520     // modal editor sheets
    static let shortcutsMaxHeight: CGFloat = 480 // shortcuts list, so its sheet fits the shortest hub
    static let sheetWidthWide: CGFloat = 620 // grid sheets (languages)
    static let popoverWidth: CGFloat = 320   // toolbar popovers
    static let searchWidth: CGFloat = 180    // inline search field's text
    static let timeColumn: CGFloat = 80      // the time beside a cancelled dictation
    static let onboardingSize = CGSize(width: 640, height: 664)
    static let onboardingStageHeight: CGFloat = 196 // the stage each setup step opens with

    // MARK: Opacity
    static let disabledOpacity: Double = 0.4

    // Color: warm paper and ink, each with a dark counterpart
    // Fog & sage: cool fog surfaces, charcoal text, one calm sage signal.
    static let paper = dynamic(light: 0xEBEFEC, dark: 0x0F1311)       // window + sidebar
    static let sheet = dynamic(light: 0xF8FAF8, dark: 0x171C1A)       // the page
    static let card = dynamic(light: 0xFFFFFF, dark: 0x1F2523)        // lifted off the page: words, lists, controls
    static let well = dynamic(light: 0xF2F4F2, dark: 0x252C29)        // pressed into a card or the page
    static let selection = dynamic(light: 0xE0E7E2, dark: 0x26302B)   // selected sidebar row
    static let hover = dynamic(light: 0xE7ECE8, dark: 0x1E2522)
    static let hairline = dynamic(light: 0xDCE1DD, dark: 0x2C3430)
    static let ink = dynamic(light: 0x1E2321, dark: 0xE9EEEB)
    // Every colour used for words reads at 4.5:1 or better on paper, sheet, card and well, in
    // light and dark. ThemeContrastTests holds that line, so check it there before lightening one.
    static let ink2 = dynamic(light: 0x525B56, dark: 0xA9B4AE)
    static let ink3 = dynamic(light: 0x656E69, dark: 0x8B9690)        // quieter than ink2
    static let inverseInk = dynamic(light: 0xFAFBFA, dark: 0x121614)
    static let signal = dynamic(light: 0x456F5C, dark: 0x7FB39C)      // the one accent
    static let signalSoft = dynamic(light: 0xE3ECE7, dark: 0x22322B)  // tinted fills behind signal
    static let keycap = dynamic(light: 0xDDE7E1, dark: 0x2A3A33)
    static let keycapEdge = dynamic(light: 0x9DB5A8, dark: 0x4C6A5C)
    static let listening = signal
    static let finishing = dynamic(light: 0x546C7B, dark: 0x9AB2C0)   // slate: working, not alarming
    static let success = dynamic(light: 0x3B7456, dark: 0x8CC4A5)
    static let danger = dynamic(light: 0xA64840, dark: 0xE0877E)

    // Derived surfaces and edges (named so views never mix their own opacities)
    static let rowHover = well.opacity(0.7)            // list row under the pointer
    static let signalWash = signalSoft.opacity(0.5)    // preview and draft cards
    static let signalEdge = signal.opacity(0.5)        // tinted borders and rules
    static let dangerSoft = danger.opacity(0.12)       // destructive hover fill
    static let track = hairline.opacity(0.5)           // bar and meter tracks
    static let fieldEdgeHover = ink3.opacity(0.6)      // menu and field border under the pointer

    // Lift: how a card stands off the page. Two soft shadows and a hair of light along the top edge.
    static let liftNear = dynamic(light: 0x18201C, lightAlpha: 0.05, dark: 0x000000, darkAlpha: 0.25)
    static let liftFar = dynamic(light: 0x18201C, lightAlpha: 0.08, dark: 0x000000, darkAlpha: 0.32)
    static let cardEdge = dynamic(light: 0x18201C, lightAlpha: 0.09, dark: 0xE9EEEB, darkAlpha: 0.06)
    static let cardEdgeLit = dynamic(light: 0x18201C, lightAlpha: 0.05, dark: 0xE9EEEB, darkAlpha: 0.13)
    static let sheetShadow = fixed(0x040A07).opacity(0.55)            // the sheet's, up onto the stage

    // Stage: the dark panel your voice appears on, the same in light and dark. Lit from the right,
    // where the silk folds. Controls and text on it always use the dark palette (`View.stage`).
    static let stageHigh = fixed(0x2C4338)
    static let stageMid = fixed(0x1B2722)
    static let stageLow = fixed(0x121916)
    static let stageShadow = dynamic(light: 0x121916, lightAlpha: 0.30, dark: 0x000000, darkAlpha: 0.40)
    static let stageInk = fixed(0xF1F4F2)
    static let stageInk2 = fixed(0xB9C7C0)
    static let stageAlert = fixed(0xF1B5AD)                            // an error on a stage
    static let stageEdge = stageInk.opacity(0.06)
    static let stageEdgeLit = stageInk.opacity(0.18)
    static let stageRule = stageInk.opacity(0.10)
    static let stageHover = stageInk.opacity(0.07)                     // a sidebar row under the pointer
    static let stageGhost = stageInk.opacity(0.10)                     // the second button on a stage, and its fields
    static let stageCursor = fixed(0xE9F6EF)                           // the lit cursor
    /// The window itself: the same light as a stage, falling from the top right.
    static let windowHigh = dynamic(light: 0x33574A, dark: 0x27463A)
    static let windowMid = dynamic(light: 0x1F322A, dark: 0x16241E)
    static let windowLow = dynamic(light: 0x131C18, dark: 0x0C1210)
    static let windowDeep = dynamic(light: 0x0E1512, dark: 0x090E0C)
    static let sheetEdge = dynamic(light: 0xFFFFFF, lightAlpha: 0.55, dark: 0xE9EEEB, darkAlpha: 0.13)
    static let creamHigh = fixed(0xFBFDFB)                             // the button and keys on a stage
    static let creamLow = fixed(0xE1EAE5)
    static let creamEdge = fixed(0x8FAA9C)                             // the side of a raised key
    static let creamInk = fixed(0x1B2722)
    // The pill's own body, a shade livelier than its cards: it is small, and floats over anything.
    static let pillHigh = fixed(0x24362E)
    static let pillLow = fixed(0x101714)
    // The black and white pill.
    static let monoHigh = fixed(0x1C1C1C)
    static let monoLow = fixed(0x050505)
    static let monoGlow = fixed(0x9A9A9A)
    static let monoInk = fixed(0xFFFFFF)
    static let monoKey = fixed(0x333333)
    static let monoKeyEdge = fixed(0x5C5C5C)
    // OG, the first pill: one flat colour.
    static let ogFill = fixed(0x121614)
    /// The pill's cards and hints: a piece of the stage, floating over other apps.
    static let pillFill = LinearGradient(colors: [stageMid, stageLow], startPoint: .top, endPoint: .bottom)
    static let pillEdge = LinearGradient(colors: [stageInk.opacity(0.24), stageInk.opacity(0.09)],
                                         startPoint: .top, endPoint: .bottom)

    // Silk: the threads on a stage and behind page titles (see SilkPattern).
    static let silkPale = fixed(0xD6ECE0)
    static let washGlow = dynamic(light: 0x7FB39C, lightAlpha: 0.26, dark: 0x7FB39C, darkAlpha: 0.14)

    // Hero: the floating pill's deep fog-green, and the sage and fog light on dark surfaces.
    static let heroBase = dynamic(light: 0x18201C, dark: 0x0E1311)
    static let heroGlow = dynamic(light: 0x7FB39C, dark: 0x7FB39C)    // sage, lit for a dark surface
    static let heroMist = dynamic(light: 0x8FA7B4, dark: 0x7F97A4)    // fog, never used as an accent

    // Motion. The three springs read the system's Reduce Motion setting each time they are used:
    // with it on they become `fade`-length eases with no overshoot, so the 100-odd call sites
    // that animate with them honour it without checking it themselves.
    /// Presses, hover, page switch, selection, button state.
    static var snappy: Animation {
        reducesMotion ? calm : .spring(response: 0.32, dampingFraction: 0.82)
    }
    /// Content appearing, numbers, checklists.
    static var gentle: Animation {
        reducesMotion ? calm : .spring(response: 0.5, dampingFraction: 0.86)
    }
    /// Fast out, soft landing, for panels and the sidebar width (Wispr's most used curve).
    static var glide: Animation {
        reducesMotion ? calm : .timingCurve(0.05, 0.6, 0.4, 0.95, duration: 0.28)
    }
    /// Colour and opacity only (hover fills, focus rings, drop targets). Not motion, so it is
    /// the same with Reduce Motion.
    static let fade = Animation.easeOut(duration: 0.12)
    /// What the springs become with Reduce Motion: a short ease, no overshoot.
    static let calm = Animation.easeInOut(duration: 0.15)
    /// Gap between items that enter one after another (sections, rows, heatmap columns).
    static let stagger: Double = 0.05
    /// How far a pressed control gives (buttons); rows and cards use `PressStyle`'s 0.98.
    static let pressScale: CGFloat = 0.97

    /// The system Reduce Motion setting, for code that has no SwiftUI environment (tokens,
    /// AppKit). Views should prefer `@Environment(\.accessibilityReduceMotion)`.
    static var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// A press scale that stays at 1 with Reduce Motion.
    static func pressed(_ isPressed: Bool, scale: CGFloat = pressScale, reduceMotion: Bool) -> CGFloat {
        isPressed && !reduceMotion ? scale : 1
    }

    private static func dynamic(light: UInt32, lightAlpha: CGFloat = 1, dark: UInt32, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return srgb(isDark ? dark : light, alpha: isDark ? darkAlpha : lightAlpha)
        })
    }

    /// The same colour in light and dark.
    private static func fixed(_ hex: UInt32) -> Color { Color(nsColor: srgb(hex)) }

    private static func srgb(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

/// Dictator's type scale. macOS defaults (13 pt body, 10 pt captions) read small in a
/// full-window app, so every view uses these steps instead of system text styles.
extension Font {
    // Display (New York serif): titles and figures
    static let hkFigureHero = Font.display(128)                         // the one figure on the stage (Insights)
    static let hkClock = Font.display(92)                               // the meeting clock
    static let hkStageLine = Font.display(68)                           // a stage that is the page: "Drop a recording."
    static let hkPageTitle = Font.display(50)                           // page titles
    static let hkDocTitle = Font.display(46)                            // a meeting's title, a dictionary letter
    static let hkProof = Font.display(42)                               // the sentence Style marks up
    static let hkStageTitle = Font.display(38)                          // a stage's line: "Drop a recording here"
    static let hkFigureXL = Font.display(44)                            // a figure in a row of figures
    static let hkTitle1 = Font.display(30)                              // onboarding steps, the word being trained
    static let hkFigureM = Font.display(28)                             // stat figures beside a label
    static let hkSheetTitle = Font.display(26)                          // modal sheet titles, hero metrics
    static let hkFigureStrip = Font.display(34)                         // the figures beside Home's record
    static let hkDisplayBand = Font.display(24)                         // section titles, banner titles
    static let hkTitle2 = Font.display(22)                              // card titles, large values
    static let hkCardTitle = Font.display(20)                           // option-card and empty-state titles
    static let hkReading = Font.display(22)                             // a meeting's summary, a rewritten sentence
    static let hkRecord = Font.display(20)                              // what you said, wherever it is on the record
    static let hkDisplayS = Font.display(18)                            // small serif labels
    static let hkQuote = Font.display(16)                               // quoted samples

    // UI (SF Pro)
    static let hkTitle3 = Font.system(size: 18, weight: .semibold)      // titles inside a card
    static let hkHeadline = Font.system(size: 16, weight: .semibold)    // emphasised row titles
    static let hkRowTitle = Font.system(size: 16, weight: .medium)      // settings and list row labels
    static let hkBody = Font.system(size: 16)                           // reading text, list rows
    static let hkCallout = Font.system(size: 15)                        // row descriptions, secondary text
    static let hkControl = Font.system(size: 15, weight: .medium)       // buttons, menus, tabs
    static let hkNav = Font.system(size: 15)                            // sidebar and settings nav rows
    static let hkSubhead = Font.system(size: 14)                        // time column, notice text
    static let hkCaption = Font.system(size: 13)                        // status lines
    static let hkMeta = Font.system(size: 12)                           // timestamps, counts
    static let hkBadge = Font.system(size: 11, weight: .semibold)       // step numbers, tiny badges

    /// Dictator's voice: New York (the system serif) at a regular weight for page titles and
    /// big figures, so headings read as written, not generated. Everything else is SF Pro.
    /// Figures take `.monospacedDigit()` where they compare.
    static func display(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

// MARK: - Motion

/// Content that rises 10 pt and fades in when it first appears, `order` steps after the rest.
/// Reduce Motion keeps the fade and drops the rise.
struct Reveal: ViewModifier {
    var order: Int
    var distance: CGFloat = 10
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : distance)
            .onAppear {
                if reduceMotion { shown = true }
                else { withAnimation(Theme.gentle.delay(Double(order) * Theme.stagger)) { shown = true } }
            }
    }
}

extension View {
    func reveal(_ order: Int = 0, distance: CGFloat = 10) -> some View {
        modifier(Reveal(order: order, distance: distance))
    }
}

// MARK: - Surfaces

/// The card surfaces, one recipe each. `surface` draws only the fill and edge, for shapes that
/// lay out their own content; `card` adds the standard padding and full width.
enum SurfaceStyle {
    /// `card` fill, standing off the page: lists, groups, stat cards. The default.
    case lifted
    /// `card` fill with a hairline and no shadow: a field or text box inside something else.
    case outlined
    /// `well` fill with a hairline: pressed in, such as a shortcut field.
    case wellOutlined
    /// `signalSoft` fill with a `signal` edge: the chosen option.
    case selected
    /// Washed `signalSoft` with a soft `signal` edge: previews and drafts.
    case tinted
    /// `signalSoft` fill, no edge: a promise or notice.
    case soft

    var fill: Color {
        switch self {
        case .lifted, .outlined: Theme.card
        case .wellOutlined: Theme.well
        case .selected, .soft: Theme.signalSoft
        case .tinted: Theme.signalWash
        }
    }

    var edge: Color {
        switch self {
        case .soft: .clear
        case .lifted: Theme.cardEdge
        case .outlined, .wellOutlined: Theme.hairline
        case .selected: Theme.signal
        case .tinted: Theme.signalEdge
        }
    }

    var edgeWidth: CGFloat {
        switch self {
        case .soft: 0
        case .selected: Theme.selectedStroke
        default: Theme.hairlineWidth
        }
    }
}

extension View {
    /// For the content of a scroll view that holds lifted cards: room for their shadows, which the
    /// scroll view would otherwise cut off. Pair with `shadowRoomOutside` on the scroll view itself.
    func shadowRoomInside() -> some View {
        padding(.horizontal, Theme.shadowRoom).padding(.vertical, Theme.s0)
    }

    /// Moves the scroll view out by the same amount, so its cards still line up with the page.
    func shadowRoomOutside() -> some View {
        padding(.horizontal, -Theme.shadowRoom).padding(.vertical, -Theme.s0)
    }
}

/// A filled shape that stands off the page: the `Theme.lift` shadows under it and an edge that is
/// lit along the top. The shadows belong to the plain shape, not to what sits on it, so a long
/// list on a card costs no more to scroll than one without.
struct LiftedShape: View {
    var fill: Color = Theme.card
    var radius: CGFloat = Theme.r2
    /// Controls sit closer to the page than cards do.
    var isControl = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(fill.shadow(.drop(color: Theme.liftNear, radius: 1, y: 1))
                       .shadow(.drop(color: Theme.liftFar, radius: isControl ? 3 : 9, y: isControl ? 2 : 6)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [Theme.cardEdgeLit, Theme.cardEdge],
                                                       startPoint: .top, endPoint: .bottom),
                                        lineWidth: Theme.hairlineWidth))
    }
}

extension View {
    /// Fill and edge of a card surface at `radius`, without padding.
    @ViewBuilder
    func surface(_ style: SurfaceStyle, radius: CGFloat = Theme.r2) -> some View {
        if style == .lifted {
            background { LiftedShape(radius: radius) }
        } else {
            background(style.fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(style.edge, lineWidth: style.edgeWidth))
        }
    }

    /// The soft fill behind a row on paper under the pointer. It reaches past the words on both
    /// sides, so they keep the page's edge.
    func hoverFill(_ isOn: Bool) -> some View {
        background {
            RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                .fill(isOn ? Theme.rowHover : .clear)
                .padding(.horizontal, -Theme.rowPaddingH)
        }
    }

    /// A full-width card: `cardPadding` inside, `r2` corners.
    func card(padding: CGFloat = Theme.cardPadding, style: SurfaceStyle = .lifted) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .surface(style)
    }
}

// MARK: - Buttons

/// Sage button for the one main action on a surface, lit from above like everything on the page.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var tint: Color = Theme.signal
    var foreground: Color = Theme.inverseInk
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.hkControl)
            .foregroundStyle(foreground)
            .hushIconSize(Theme.iconM)
            .hushIconHover(hovering && isEnabled)
            .padding(.horizontal, Theme.s4)
            .frame(height: Theme.controlHeight)
            .background {
                let shape = RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                shape.fill(tint)
                    .overlay(shape.fill(LinearGradient(colors: [.white.opacity(hovering ? 0.2 : 0.11), .white.opacity(0)],
                                                       startPoint: .top, endPoint: .bottom)))
                    .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.24), .white.opacity(0)],
                                                               startPoint: .top, endPoint: .center),
                                                lineWidth: Theme.hairlineWidth))
                    .shadow(color: tint.opacity(isEnabled ? (hovering ? 0.36 : 0.24) : 0), radius: 5, y: 3)
                    .opacity(isEnabled ? 1 : Theme.disabledOpacity)
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .scaleEffect(Theme.pressed(configuration.isPressed, scale: 0.97, reduceMotion: reduceMotion))
            .onHover { hovering = $0 }
            .animation(Theme.fade, value: hovering)
            .animation(Theme.snappy, value: configuration.isPressed)
            .animation(Theme.fade, value: hovering)
    }
}

/// Neutral lifted button for secondary actions, such as a settings row's "Change".
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var minWidth: CGFloat? = nil
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.hkControl)
            .foregroundStyle(Theme.ink.opacity(isEnabled ? 1 : Theme.disabledOpacity))
            .hushIconSize(Theme.iconM)
            .hushIconHover(hovering && isEnabled)
            .padding(.horizontal, Theme.s4)
            .frame(minWidth: minWidth)
            .frame(height: Theme.controlHeight)
            // The hairline keeps the edge visible on a card of the same colour, and in dark mode.
            .background {
                LiftedShape(fill: hovering && isEnabled ? Theme.well : Theme.card,
                            radius: Theme.controlRadius, isControl: true)
                    .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: Theme.hairlineWidth))
                    .opacity(isEnabled ? 1 : 0.7)
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .scaleEffect(Theme.pressed(configuration.isPressed, scale: 0.97, reduceMotion: reduceMotion))
            .onHover { hovering = $0 }
            .animation(Theme.fade, value: hovering)
            .animation(Theme.snappy, value: configuration.isPressed)
            .animation(Theme.fade, value: hovering)
    }
}

/// The one button on a stage: a cream key, lit from above.
struct StageButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.stageControlRadius, style: .continuous)
        configuration.label
            .font(.hkControl)
            .foregroundStyle(Theme.creamInk)
            .hushIconSize(Theme.iconM)
            .hushIconHover(hovering && isEnabled)
            .padding(.horizontal, Theme.s4 + Theme.s0)
            .frame(height: Theme.stageButton)
            .background {
                shape.fill(LinearGradient(colors: [Theme.creamHigh, hovering ? Theme.creamHigh : Theme.creamLow],
                                          startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(hovering ? 0.45 : 0.32), radius: hovering ? 10 : 7, y: hovering ? 6 : 4)
            }
            .opacity(isEnabled ? 1 : 0.55)
            .contentShape(shape)
            .scaleEffect(Theme.pressed(configuration.isPressed, reduceMotion: reduceMotion))
            .onHover { hovering = $0 }
            .animation(Theme.snappy, value: configuration.isPressed)
            .animation(Theme.fade, value: hovering)
    }
}

/// The second button on a stage: a pane of the stage's own light.
struct StageGhostButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.stageControlRadius, style: .continuous)
        configuration.label
            .font(.hkControl)
            .foregroundStyle(Theme.stageInk)
            .hushIconSize(Theme.iconM)
            .hushIconHover(hovering && isEnabled)
            .padding(.horizontal, Theme.s4 + Theme.s0)
            .frame(height: Theme.stageButton)
            .background(Theme.stageInk.opacity(hovering && isEnabled ? 0.17 : 0.10), in: shape)
            .overlay(shape.strokeBorder(Theme.stageRule, lineWidth: Theme.hairlineWidth))
            .opacity(isEnabled ? 1 : 0.55)
            .contentShape(shape)
            .scaleEffect(Theme.pressed(configuration.isPressed, reduceMotion: reduceMotion))
            .onHover { hovering = $0 }
            .animation(Theme.snappy, value: configuration.isPressed)
            .animation(Theme.fade, value: hovering)
    }
}

/// Red-text neutral button for destructive actions; the confirmation dialog does the warning.
struct DestructiveButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.hkControl)
            .foregroundStyle(Theme.danger.opacity(isEnabled ? 1 : Theme.disabledOpacity))
            .hushIconSize(Theme.iconM)
            .hushIconHover(hovering && isEnabled)
            .padding(.horizontal, Theme.s4)
            .frame(height: Theme.controlHeight)
            .background(hovering && isEnabled ? Theme.dangerSoft : Theme.hover,
                        in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .scaleEffect(Theme.pressed(configuration.isPressed, scale: 0.97, reduceMotion: reduceMotion))
            .onHover { hovering = $0 }
            .animation(Theme.fade, value: hovering)
            .animation(Theme.snappy, value: configuration.isPressed)
    }
}

/// Square icon-only control that shows a soft fill on hover.
struct IconButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        let lit = hovering && isEnabled
        configuration.label
            .labelStyle(.iconOnly)
            .font(.hkControl)
            .foregroundStyle(lit ? Theme.ink : Theme.ink2)
            .opacity(isEnabled ? 1 : Theme.disabledOpacity)
            .hushIconSize(Theme.iconM)
            .hushIconHover(lit)
            .frame(width: Theme.fieldHeight, height: Theme.fieldHeight)
            .background(lit ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.r3, style: .continuous))
            .contentShape(Rectangle())
            .scaleEffect(Theme.pressed(configuration.isPressed, scale: 0.9, reduceMotion: reduceMotion))
            .onHover { hovering = $0 }
            .animation(Theme.fade, value: hovering)
            .animation(Theme.snappy, value: configuration.isPressed)
    }
}

/// A row or card that gives a little under the pointer when pressed.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var scale: CGFloat = 0.98

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(Theme.pressed(configuration.isPressed, scale: scale, reduceMotion: reduceMotion))
            .animation(Theme.snappy, value: configuration.isPressed)
    }
}

// MARK: - Keycaps

/// One key, drawn in the sage highlight used wherever Dictator shows a shortcut.
struct Keycap: View {
    var glyph: String
    var size: CGFloat = 13

    var body: some View {
        Text(glyph)
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.ink)
            .frame(minWidth: size * 1.85, minHeight: size * 1.85)
            .padding(.horizontal, glyph.count > 1 ? size * 0.46 : 0)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                        .fill(Theme.keycapEdge)
                        .offset(y: size * 0.115)
                    RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                        .fill(Theme.keycap)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                .strokeBorder(Theme.keycapEdge, lineWidth: Theme.hairlineWidth))
    }
}

/// A real key, raised and lit, for the headline on Home's stage: "Hold [fn] and talk."
struct RaisedKey: View {
    var glyph: String
    /// The size of the type it sits beside.
    var size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
        Text(glyph)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(Theme.creamInk)
            .padding(.horizontal, size * 0.24)
            .frame(minWidth: size * 0.98, minHeight: size * 0.84)
            .background {
                ZStack {
                    shape.fill(Theme.creamEdge).offset(y: size * 0.085)
                        .shadow(color: .black.opacity(0.35), radius: size * 0.16, y: size * 0.1)
                    shape.fill(LinearGradient(colors: [Theme.creamHigh, Theme.creamLow], startPoint: .top, endPoint: .bottom))
                    shape.strokeBorder(LinearGradient(colors: [.white, .white.opacity(0)], startPoint: .top, endPoint: .center),
                                       lineWidth: Theme.hairlineWidth)
                }
            }
    }
}

/// Renders a compact shortcut label such as "⌥⇧D" as a row of keycaps.
struct KeycapShortcut: View {
    var label: String
    var size: CGFloat = 13

    var body: some View {
        HStack(spacing: size * 0.28) {
            ForEach(Array(Self.keys(in: label).enumerated()), id: \.offset) { _, key in
                Keycap(glyph: key, size: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Shortcut \(label)")
    }

    /// Splits "⌥⇧D" into one key per modifier glyph plus the key, keeping word keys such as
    /// "fn", "F5", "Space" and "Mouse 4" whole.
    static func keys(in label: String) -> [String] {
        if label.hasPrefix("fn") { return ["fn"] + keys(in: String(label.dropFirst(2))) }
        let modifiers = label.prefix { "⌃⌥⇧⌘".contains($0) }
        let key = label.dropFirst(modifiers.count)
        return modifiers.map(String.init) + (key.isEmpty ? [] : [String(key)])
    }
}

// MARK: - State icon

/// Stable, native state glyphs around Dictator's own mark. Status changes stay legible
/// without continuously rebuilding a custom path while the UI is scrolling or recording.
struct StateIcon: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    enum Phase: Equatable { case idle, listening, working, done }

    var phase: Phase
    var level: Float = 0

    private var normalizedLevel: CGFloat { CGFloat(min(1, max(0, level))) }

    var body: some View {
        Group {
            switch phase {
            case .idle:
                Image(nsImage: MenuBarIcon.image(.ready)).renderingMode(.template).resizable().scaledToFit()
            case .listening:
                Image(systemName: "waveform")
                    .font(.system(size: Theme.iconL, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .scaleEffect(x: 1, y: 0.82 + normalizedLevel * 0.36)
                    .opacity(0.76 + normalizedLevel * 0.24)
                    .animation(reduceMotion ? nil : .linear(duration: 0.09), value: normalizedLevel)
            case .working:
                Image(systemName: "hourglass")
                    .font(.system(size: Theme.iconL, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
            case .done:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: Theme.iconL, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
            }
        }
        .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
        .accessibilityHidden(true)
    }
}

// MARK: - Small pieces

/// Small rounded chip for status and context such as the active writing mode.
struct StatusChip: View {
    var title: String
    var icon: HushIcon
    var tint: Color = Theme.ink2

    var body: some View {
        Label(title, icon: icon)
            .hushIconSize(Theme.iconS)
            .font(.hkCaption.weight(.medium))
            .foregroundStyle(tint)
            .padding(.horizontal, Theme.s3)
            .frame(height: Theme.chipHeight)
            .background(Theme.well, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: Theme.hairlineWidth))
    }
}

/// Uppercase section label used above lists and groups.
struct SectionLabel: View {
    var title: String

    var body: some View {
        // Sentence case, untracked, the body face a step smaller (no tracked capitals).
        Text(title)
            .font(.hkCaption.weight(.medium))
            .foregroundStyle(Theme.ink2)
    }
}
