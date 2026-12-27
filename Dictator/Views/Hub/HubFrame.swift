import SwiftUI

// The hub's frame. The window is one dark stage, with one silk running across the whole of it that
// answers your voice on every page. What you do stands on the stage, in the band at the top. What
// you said is written on a single sheet of paper laid over it. The sheet belongs to the window, not
// to the page, so moving between pages slides its edge up or down and the words change on it.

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

/// How far down the window the sheet starts.
enum HubBand {
    static func height(for screen: AppModel.Screen, isRecording: Bool = false, windowHeight: CGFloat) -> CGFloat {
        let full: CGFloat = switch screen {
        case .dictation: Theme.bandHome
        case .insights: Theme.bandInsights
        case .files: Theme.bandFiles
        case .meetings: isRecording ? Theme.bandRecording : Theme.bandShort
        case .style, .transforms, .personalization, .settings: Theme.bandShort
        // The lab keeps its titles on paper.
        case .setup, .train, .evaluate, .use: Theme.toolbarHeight
        }
        guard full > Theme.bandShort else { return full }
        return max(Theme.bandShort, min(full, (windowHeight * Theme.bandShare).rounded()))
    }
}

/// What moves the sheet's edge, so the edge and the words on it move as one.
private struct BandState: Equatable {
    var screen: AppModel.Screen
    var isRecording: Bool
}

private extension AppModel {
    var bandState: BandState { BandState(screen: screen, isRecording: meetingNotes.isCapturing) }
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
    @Environment(\.hubWindow) private var window

    var body: some View {
        let state = model.bandState
        SheetShape()
            .fill(Theme.sheet)
            .shadow(color: Theme.sheetShadow, radius: 22, y: -8)
            .overlay {
                // The lit edge of the paper, along its top only.
                SheetShape().stroke(LinearGradient(colors: [Theme.sheetEdge, Theme.sheetEdge.opacity(0)],
                                                   startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.06)),
                                    lineWidth: Theme.hairlineWidth)
            }
            .padding(.top, HubBand.height(for: state.screen, isRecording: state.isRecording, windowHeight: window.height))
            .animation(Theme.gentle, value: state)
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
    @Environment(AppModel.self) private var model
    @Environment(\.hubWindow) private var window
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
        let isRecording = model.meetingNotes.isCapturing
        VStack(spacing: 0) {
            header
                .frame(maxWidth: fillsWidth ? .infinity : Theme.homeWidth, alignment: .leading)
                .padding(.horizontal, Theme.pageGutter)
                .padding(.bottom, Theme.bandFoot)
                .frame(maxWidth: .infinity)
                .frame(height: HubBand.height(for: screen, isRecording: isRecording,
                                              windowHeight: window.height),
                       alignment: .bottom)
                .foregroundStyle(Theme.stageInk)
                .environment(\.colorScheme, .dark)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .clipShape(SheetShape())
        }
        .animation(Theme.gentle, value: isRecording)
    }
}

/// A page's title on the stage, with its actions at the right, on the same foot.
struct StageHeader<Actions: View>: View {
    var title: String
    var subtitle: String
    @ViewBuilder var actions: Actions

    init(_ title: String, subtitle: String, @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.subtitle = subtitle
        self.actions = actions()
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: Theme.s5) {
            VStack(alignment: .leading, spacing: Theme.s2) {
                Text(title)
                    .font(.hkPageTitle)
                    .tracking(-1.4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("page.header")
                Text(subtitle)
                    .font(.hkCallout)
                    .foregroundStyle(Theme.stageInk2)
                    .lineLimit(2)
                    .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            HStack(spacing: Theme.controlGap) { actions }
                .fixedSize()
        }
        .reveal(0)
    }
}

extension StageHeader where Actions == EmptyView {
    init(_ title: String, subtitle: String) {
        self.init(title, subtitle: subtitle) { EmptyView() }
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
                .frame(maxWidth: .infinity)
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
