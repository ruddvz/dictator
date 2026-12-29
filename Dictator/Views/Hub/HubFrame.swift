import SwiftUI

// The hub's frame. The window is one dark stage, with one silk running across the whole of it that
// answers your voice on every page. What you do stands on the stage, in the band at the top. What
// you said is written on a single sheet of paper laid over it. The sheet belongs to the window, not
// to the page: its edge and the title above it stand in the same place on every page, and only the
// words change.

// MARK: - Window

private struct HubWindowKey: EnvironmentKey {
    static let defaultValue = Theme.windowSize
}

extension EnvironmentValues {
    /// The hub window's size, for a page that folds its side column in a narrow window.
    var hubWindow: CGSize {
        get { self[HubWindowKey.self] }
        set { self[HubWindowKey.self] = newValue }
    }
}

/// How far down the window the sheet starts: the same on every page. The lab keeps its titles on
/// paper, so there it starts under the toolbar.
enum HubBand {
    static func height(for screen: AppModel.Screen) -> CGFloat {
        ContentView.labScreens.contains(screen) ? Theme.toolbarHeight : Theme.band
    }
}

/// The sheet's outline: two round corners at the top, running off the bottom of the window.
struct SheetShape: Shape {
    func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(topLeadingRadius: Theme.sheetRadius, bottomLeadingRadius: 0,
                               bottomTrailingRadius: 0, topTrailingRadius: Theme.sheetRadius,
                               style: .continuous).path(in: rect)
    }
}

/// The empty sheet. It outlives the pages, so its edge can slide between them.
struct HubSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let height = HubBand.height(for: model.screen)
        SheetShape()
            .fill(Theme.sheet)
            .shadow(color: Theme.sheetShadow, radius: 22, y: -8)
            .overlay {
                // The lit edge of the paper, along its top only.
                SheetShape().stroke(LinearGradient(colors: [Theme.sheetEdge, Theme.sheetEdge.opacity(0)],
                                                   startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.06)),
                                    lineWidth: Theme.hairlineWidth)
            }
            .padding(.top, height)
            .animation(Theme.gentle, value: height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The window's stage: green dark, lit from the top right, and the silk across it.
struct HubStage: View {
    @Environment(AppModel.self) private var model

    private var isWorking: Bool {
        model.isStartingDictation || model.isStartingSelectedTextEdit
            || model.isFinalizingDictation || model.transcriber.isFinalizing || model.isFinalizingSelectedTextEdit
            || model.meetingNotes.isStarting || model.meetingNotes.isFinalizing
            || model.fileTranscriber.isTranscribing || model.whisperFileTranscriber.isTranscribing
            || model.parakeetFileTranscriber.isTranscribing
    }

    var body: some View {
        ZStack(alignment: .top) {
            StageLight()
            // Only the silk follows the level, so nothing else in the window redraws with the voice.
            IsolatedHost {
                VoiceLevel(audio: model.audio, meeting: model.meetingNotes) { level in
                    SilkView(pattern: .window, energy: SilkView.energy(level: level), isWorking: isWorking)
                }
            }
            .frame(height: Theme.silkHeight)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Green dark, lit from the top right: the window, and the first run's sheet.
struct StageLight: View {
    var body: some View {
        EllipticalGradient(stops: [.init(color: Theme.windowHigh, location: 0),
                                   .init(color: Theme.windowMid, location: 0.38),
                                   .init(color: Theme.windowLow, location: 0.75),
                                   .init(color: Theme.windowDeep, location: 1)],
                           center: UnitPoint(x: 0.78, y: 0.08),
                           startRadiusFraction: 0, endRadiusFraction: 0.7)
    }
}

/// Whoever is listening: the meeting, or dictation. Zero at rest.
private struct VoiceLevel<Content: View>: View {
    let audio: AudioService
    let meeting: MeetingNotesService
    @ViewBuilder var content: (Float) -> Content

    var body: some View {
        content(meeting.isCapturing ? meeting.activeAudioLevel : audio.isRunning ? audio.level : 0)
    }
}

// MARK: - Page

/// One hub page: what stands on the stage, and what is written on the sheet below it.
struct HubPage<Header: View, Content: View>: View {
    /// Its own screen, not the model's: a page on its way out keeps its place while it fades.
    var screen: AppModel.Screen
    /// The page is split down the sheet, so its words start at the edge in a wide window too.
    var fillsWidth: Bool
    var header: Header
    var content: Content

    init(_ screen: AppModel.Screen, fillsWidth: Bool = false,
         @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.screen = screen
        self.fillsWidth = fillsWidth
        self.header = header()
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .frame(maxWidth: fillsWidth ? .infinity : Theme.homeWidth, alignment: .leading)
                .padding(.horizontal, Theme.pageGutter)
                .padding(.bottom, Theme.bandFoot)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: HubBand.height(for: screen), alignment: .bottom)
                .foregroundStyle(Theme.stageInk)
                .environment(\.colorScheme, .dark)
            content
                // From the title's own edge, so a wide window doesn't move the words sideways either.
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipShape(SheetShape())
        }
    }
}

/// The top of every page: its title on the stage, one line under it, and its actions at the right,
/// all on the same foot. Both lines keep their height whatever is in them, so no title stands
/// higher or lower than the last page's.
struct StageHeader<Title: View, Actions: View>: View {
    var subtitle: String
    /// The line under the title is something going wrong.
    var isAlert: Bool
    var title: Title
    var actions: Actions

    init(subtitle: String, isAlert: Bool = false, @ViewBuilder title: () -> Title, @ViewBuilder actions: () -> Actions) {
        self.subtitle = subtitle
        self.isAlert = isAlert
        self.title = title()
        self.actions = actions()
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: Theme.s5) {
            VStack(alignment: .leading, spacing: Theme.s2) {
                title
                    .font(.hkPageTitle)
                    .tracking(-1.4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(height: Theme.stageTitle, alignment: .leading)
                Text(subtitle)
                    .font(.hkCallout)
                    .foregroundStyle(isAlert ? Theme.stageAlert : Theme.stageInk2)
                    .lineLimit(isAlert ? 2 : 1)
                    .minimumScaleFactor(0.85)
                    .contentTransition(.opacity)
                    .help(subtitle)
                    // An alert may need a second line. It runs into the foot, so the title stays put.
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(height: Theme.stageSubtitle, alignment: .top)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: Theme.controlGap) { actions }
                .fixedSize()
        }
        .reveal(0)
    }
}

extension StageHeader where Title == StageTitle {
    init(_ title: String, subtitle: String, isAlert: Bool = false, @ViewBuilder actions: () -> Actions) {
        self.init(subtitle: subtitle, isAlert: isAlert, title: { StageTitle(text: title) }, actions: actions)
    }
}

extension StageHeader where Title == StageTitle, Actions == EmptyView {
    init(_ title: String, subtitle: String) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

/// A page title that is plain words.
struct StageTitle: View {
    var text: String

    var body: some View {
        Text(text)
            .truncationMode(.middle)
            .contentTransition(.opacity)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("page.header")
    }
}

/// The words on the sheet: one scrolling column, `sectionGap` between sections, on the same left
/// edge as the title above it.
struct SheetScroll<Content: View>: View {
    /// Names the top of the column, for a page that scrolls back to it.
    var top: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s6) { content }
                .frame(maxWidth: Theme.homeWidth, alignment: .leading)
                .padding(.horizontal, Theme.pageGutter)
                .padding(.top, Theme.sheetTop)
                .padding(.bottom, Theme.s7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(top ?? "sheet")
        }
        .scrollIndicators(.automatic)
    }
}

/// The hairline between two columns on the sheet.
struct ColumnRule: View {
    var body: some View {
        Rectangle().fill(Theme.hairline).frame(width: Theme.hairlineWidth)
    }
}

/// The text cursor that marks where you are, in the sidebar and in Settings. It slides from line
/// to line.
struct CursorBar: View {
    /// Lit, for the stage; otherwise the accent, for paper.
    var isLit = true

    var body: some View {
        Capsule()
            .fill(isLit ? Theme.stageCursor : Theme.signal)
            .frame(width: Theme.cursorBar.width, height: Theme.cursorBar.height)
            .shadow(color: isLit ? Theme.silkPale.opacity(0.75) : .clear, radius: 6)
            .accessibilityHidden(true)
    }
}
