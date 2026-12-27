import SwiftUI

enum CleanupLevel: String, CaseIterable, Identifiable {
    case raw = "Raw"
    case clean = "Clean"
    case polished = "Polished"

    var id: String { rawValue }

    var detail: String {
        switch self {
        case .raw: "Every hesitation, repeated word and false start is kept."
        case .clean: "Drops um, uh, stutters and “no actually” backtracks, with rules on this Mac."
        case .polished: "Clean, plus an on-device model for the fillers rules miss, and punctuation."
        }
    }

    var sampleBefore: String {
        "Um, we could, like, meet at four PM, no actually 5 PM."
    }

    func sampleAfter(hasAI: Bool) -> String {
        switch self {
        case .raw:
            return "Um, we could, like, meet at four PM, no actually 5 PM."
        case .clean:
            return "We could meet at 5 PM."
        case .polished:
            return hasAI ? "We could meet at 5:00 PM." : "We could meet at 5 PM."
        }
    }
}

/// Tone and cleanup levels: raw, clean or polished, previewed on real sentences with
/// the same on-device formatter dictation uses.
struct StyleView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.hubWindow) private var window

    private var currentCleanupLevel: CleanupLevel {
        if !model.cleansDictationFillers && !model.appliesSpokenCorrections { return .raw }
        if model.polishesWithAppleIntelligence && DictationSmartCleanup.isAvailable { return .polished }
        return .clean
    }

    /// Fillers and corrections can be switched apart in Settings, which no level describes exactly.
    private var isCustom: Bool { model.cleansDictationFillers != model.appliesSpokenCorrections }

    private func setCleanupLevel(_ level: CleanupLevel) {
        withAnimation(Theme.snappy) {
            switch level {
            case .raw:
                model.appliesSpokenCorrections = false
                model.cleansDictationFillers = false
                model.polishesWithAppleIntelligence = false
            case .clean:
                model.appliesSpokenCorrections = true
                model.cleansDictationFillers = true
                model.polishesWithAppleIntelligence = false
            case .polished:
                model.appliesSpokenCorrections = true
                model.cleansDictationFillers = true
                model.polishesWithAppleIntelligence = true
            }
        }
    }

    private var isNarrow: Bool { window.width < Theme.narrowWindow }

    var body: some View {
        HubPage(.style) {
            StageHeader("Style", subtitle: "You do the talking. Choose how strictly it is edited, and how it sounds in each app.")
        } content: {
            SheetScroll {
                cleanup.reveal(1)
                tones.reveal(2)
            }
        }
        .onChange(of: DictationSmartCleanup.isAvailable) { _, available in
            if !available && model.polishesWithAppleIntelligence {
                model.polishesWithAppleIntelligence = false
            }
        }
    }

    // MARK: Cleanup

    private var cleanup: some View {
        VStack(alignment: .leading, spacing: Theme.s5) {
            let layout = isNarrow ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.s6))
                : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.splitGap))
            layout {
                CleanupProof(level: currentCleanupLevel,
                             hasAI: currentCleanupLevel == .polished || DictationSmartCleanup.isAvailable)
                CleanupTrack(level: currentCleanupLevel, isPolishAvailable: DictationSmartCleanup.isAvailable,
                             choose: setCleanupLevel)
                    .frame(width: isNarrow ? nil : Theme.railWidth + Theme.s6)
            }
            if !DictationSmartCleanup.hasAppleIntelligence { localModelRow }
            Text((isCustom ? "One of these rules is switched off in Settings › Cleanup. " : "")
                 + "Your raw transcript stays in History, whichever you choose.")
                .font(.hkCaption)
                .foregroundStyle(Theme.ink3)
        }
    }

    // MARK: Tone

    /// Every kind of app and its tone, all on the page at once.
    private var tones: some View {
        VStack(alignment: .leading, spacing: Theme.s2) {
            HStack(spacing: Theme.s2) {
                SectionTitle("Tone, app by app")
                Spacer(minLength: Theme.s2)
                Button("App profiles →") { model.openSettings(.cleanup) }
                    .buttonStyle(.plain)
                    .font(.hkCallout.weight(.medium))
                    .foregroundStyle(Theme.signal)
            }
            VStack(spacing: 0) {
                ForEach(DictationContext.allCases) { context in
                    if context != DictationContext.allCases.first { RowDivider() }
                    ToneRow(context: context, tone: tone(for: context), isNarrow: isNarrow)
                }
            }
            Text("Code mode is never restyled, and snippets keep the text you wrote.")
                .font(.hkCaption)
                .foregroundStyle(Theme.ink3)
                .padding(.top, Theme.s2)
        }
        .padding(.top, Theme.s5)
        .overlay(alignment: .top) { RowDivider() }
    }

    private func tone(for context: DictationContext) -> Binding<DictationTone> {
        Binding(get: { model.dictationToneSettings.tone(for: context) },
                set: { model.dictationToneSettings.tones[context] = $0 })
    }

    /// Without Apple Intelligence, Polished runs on a small model you download here.
    private var localModelRow: some View {
        HStack(alignment: .center, spacing: Theme.s4) {
            Glyph(.sparkle, size: Theme.iconL)
                .foregroundStyle(Theme.ink2)
            Text(LocalCleanupModel.shared.statusDescription)
                .font(.hkCallout)
                .foregroundStyle(isLocalModelFailed ? Theme.danger : Theme.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            LocalCleanupModelControls(isLocked: model.audio.isRunning || model.isFinalizingDictation)
        }
        .card(style: .soft)
    }

    private var isLocalModelFailed: Bool {
        if case .failed = LocalCleanupModel.shared.phase { return true }
        return false
    }
}

/// One kind of app: which ones, a line in the tone they get, and the choice.
private struct ToneRow: View {
    var context: DictationContext
    @Binding var tone: DictationTone
    var isNarrow: Bool

    var body: some View {
        HStack(alignment: .center, spacing: Theme.s5) {
            VStack(alignment: .leading, spacing: Theme.s0) {
                Text(context.rawValue).font(.hkRowTitle)
                Text(context.exampleApps.prefix(3).joined(separator: ", "))
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink3)
                    .lineLimit(1)
                    .help(context.exampleApps.formatted(.list(type: .and)))
                if isNarrow { sample.padding(.top, Theme.s2) }
            }
            .frame(width: isNarrow ? nil : Theme.menuWidth, alignment: .leading)
            if !isNarrow { sample }
            Spacer(minLength: 0)
            SegmentedChoice(selection: $tone, options: DictationTone.allCases.map { ($0, $0.rawValue) },
                            label: "Tone in \(context.rawValue.lowercased())")
                .help(tone.detail)
        }
        .padding(.vertical, Theme.s4)
    }

    private var sample: some View {
        Text("“\(tone.apply(to: context.sample))”")
            .font(.hkDisplayS)
            .lineSpacing(Theme.leading)
            .foregroundStyle(Theme.ink)
            .contentTransition(.opacity)
            .fixedSize(horizontal: false, vertical: true)
    }
}
