import AVFoundation
import SwiftUI

struct DictationView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.hubWindow) private var window
    @State private var confirmClearHistory = false
    @State private var historySearch = ""
    @State private var searching = false
    @State private var reader = HistoryReader()

    var body: some View {
        HubPage(.dictation) {
            HomeStage(holds: holds, hasProblem: problem != nil).reveal(0)
        } content: {
            ScrollViewReader { proxy in
                SheetScroll(top: Self.top) {
                    // The words being taken down come first, then at most one next step, then the record.
                    problemNotice
                    if showsComposer {
                        composer
                            .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .top)),
                                                    removal: .opacity))
                    }
                    HStack(alignment: .top, spacing: Theme.splitGap) {
                        VStack(alignment: .leading, spacing: Theme.s5) {
                            NextStepRow()
                            historySection { entry in
                                model.restoreDictation(entry)
                                // The transcript opens at the top of the sheet, out of sight of a row further down.
                                withAnimation(Theme.gentle) { proxy.scrollTo(Self.top, anchor: .top) }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if !isNarrow, model.usageLedger.totalWords > 0 {
                            RecordColumn()
                                .frame(width: Theme.recordColumn)
                                .padding(.leading, Theme.s5)
                                .overlay(alignment: .leading) { ColumnRule() }
                                .reveal(2)
                        }
                    }
                    .reveal(1)
                }
                .animation(Theme.gentle, value: problem)
                .animation(Theme.gentle, value: showsComposer)
            }
        }
        .task(id: model.dictationShortcutNeedsAttention) {
            guard model.dictationShortcutNeedsAttention else { return }
            while !Task.isCancelled && model.dictationShortcutNeedsAttention {
                model.refreshFunctionKeyStatus()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onDisappear { reader.stop() }
        .confirmationDialog(!model.dictationHistoryArchiveUnreadable
                            ? "Delete all recent dictations?" : "Remove unreadable dictation archive?",
                            isPresented: $confirmClearHistory, titleVisibility: .visible) {
            Button(!model.dictationHistoryArchiveUnreadable ? "Delete all dictations" : "Remove archive",
                   role: .destructive) { model.clearDictationHistory() }
        } message: {
            if let recoveryCopyURL = model.dictationHistoryRecoveryCopyURL {
                Text("Dictator kept a recovery copy at \(recoveryCopyURL.path). Removing the unreadable file lets new dictations save normally.")
            } else if model.dictationHistoryArchiveUnreadable {
                Text("Dictator could not make a recovery copy. The original file remains in place until you remove it.")
            } else {
                Text("This deletes saved dictations from this Mac. It does not delete training recordings.")
            }
        }
    }

    private static let top = "homeTop"
    /// The figures give their column to the words when the window is narrow. Insights still has them.
    private var isNarrow: Bool { window.width < Theme.narrowWindow }

    // MARK: Problem

    /// What stops dictation from working, first on the sheet.
    @ViewBuilder
    private var problemNotice: some View {
        if let problem {
            HStack(spacing: Theme.s3) {
                Glyph(.warning, size: Theme.iconL).foregroundStyle(Theme.finishing)
                Text(problem)
                    .font(.hkCallout.weight(.medium))
                    .foregroundStyle(Theme.finishing)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Theme.s2)
                if problemIsAccessibility {
                    Button("Check access") { model.requestFunctionKeyAccessibilityAccess() }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("Open Settings") {
                        model.openAccessibilitySettings()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
            .card(padding: Theme.s3)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    private var holds: Bool {
        model.dictationShortcut.usesFunctionKey || model.dictationCaptureBehavior == .hold
    }

    /// The fn key needs Accessibility access, which only the person can grant.
    private var problemIsAccessibility: Bool {
        model.audio.error == nil && model.transcriber.error == nil && model.dictationShortcutNeedsAttention
            && model.dictationShortcutStatus.contains("Accessibility")
    }

    private var problem: String? {
        if let error = model.audio.error ?? model.transcriber.error { return error }
        return model.dictationShortcutNeedsAttention ? model.dictationShortcutStatus : nil
    }

    // MARK: State

    private var isEditingSelection: Bool {
        model.isStartingSelectedTextEdit || model.isSelectedTextEditCapturing || model.isFinalizingSelectedTextEdit
    }

    private var isBusy: Bool {
        model.isStartingDictation || model.audio.isRunning || model.isFinalizingDictation
            || model.transcriber.isFinalizing || isEditingSelection
    }

    private var isFinishing: Bool {
        model.isFinalizingDictation || model.transcriber.isFinalizing || model.isFinalizingSelectedTextEdit
    }

    private var hasText: Bool {
        !model.transcriber.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var showsComposer: Bool { (isBusy && !isEditingSelection) || hasText }

    private var statePhase: StateIcon.Phase {
        model.audio.isRunning ? .listening : model.isStartingDictation || isFinishing ? .working : .idle
    }

    // MARK: Composer

    /// Your words, landing on the paper as you say them, then yours to edit and send on.
    private var composer: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            HStack(spacing: Theme.s2) {
                LiveLevel(model.audio) { level in
                    StateIcon(phase: statePhase == .idle ? .done : statePhase, level: level)
                }
                    .frame(width: Theme.iconL, height: Theme.iconL)
                    .foregroundStyle(model.audio.isRunning ? Theme.listening : Theme.ink)
                Text(model.isSelectedTextEditCapturing ? "Listening for your edit"
                     : model.isFinalizingSelectedTextEdit ? "Applying your edit"
                     : model.isStartingDictation
                        ? (model.audio.isStarting ? "Waiting for microphone…" : "Getting ready…")
                     : model.audio.isRunning ? "Listening" : isFinishing ? "Transcribing" : "Latest dictation")
                    .font(.hkCallout.weight(.semibold))
                modeMenu
                if !model.rawDictationText.isEmpty, let target = model.activeDictationTarget {
                    StatusChip(title: target, icon: .window)
                        .help("Dictated from \(target) · \(contextHintSummary)")
                }
                Spacer(minLength: Theme.s2)
                if hasText, !isBusy {
                    Button("Clear", icon: .close) { model.clearCurrentDictation() }
                        .buttonStyle(IconButtonStyle())
                        .help("Clear the current transcript")
                }
            }

            transcriptEditor

            if let suggestion = model.correctionLearningSuggestion {
                HStack(spacing: Theme.s3) {
                    VStack(alignment: .leading, spacing: Theme.s1) {
                        Text("Learn this correction?")
                            .font(.hkControl.weight(.semibold))
                        Text("“\(suggestion.recognized)” → “\(suggestion.corrected)” · only the corrected word is saved on this Mac")
                            .font(.hkCaption)
                            .foregroundStyle(Theme.ink2)
                            .lineLimit(2)
                    }
                    Spacer(minLength: Theme.s2)
                    Button("Add word") { model.learnCurrentCorrectionSuggestion() }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("Dismiss vocabulary suggestion", icon: .close) { model.dismissCorrectionLearningSuggestion() }
                        .buttonStyle(IconButtonStyle())
                        .help("Don’t add this word")
                }
                .padding(.horizontal, Theme.s3)
                .padding(.vertical, Theme.s2)
                .background(Theme.well, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else if let feedback = model.correctionLearningFeedback {
                HStack(spacing: Theme.s2) {
                    Text(feedback)
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                    Spacer(minLength: Theme.s2)
                    if model.canUndoCorrectionLearning {
                        Button("Undo") { model.undoCorrectionLearning() }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                }
                .padding(.horizontal, Theme.s3)
                .padding(.vertical, Theme.s2)
                .transition(.opacity)
            }

            HStack(spacing: Theme.s2) {
                Button("Insert", icon: .insert) { model.insertDictationText() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!model.insertion.isEnabled || isBusy || !hasText)
                    .help(model.insertion.isEnabled ? "Insert into the app you dictated from" : "Turn on typing in Settings › Typing")
                CopyButton { model.copyDictationText() }
                    .disabled(isBusy || !hasText)
                if !isBusy, !model.rawDictationText.isEmpty, model.rawDictationText != model.transcriber.text {
                    Button("Original", icon: .undo) { model.restoreRawTranscript() }
                        .buttonStyle(SecondaryButtonStyle())
                        .help("Show what you said before cleanup")
                }
                Spacer()
                if !model.insertion.status.isEmpty {
                    Text(model.insertion.status)
                        .font(.hkCaption)
                        .foregroundStyle(model.insertion.requiresReviewAfterInsertion ? Theme.finishing : Theme.ink3)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(model.insertion.status)
                }
            }
        }
        .padding(.bottom, Theme.s5)
        .overlay(alignment: .bottom) { RowDivider() }
        .animation(Theme.snappy, value: model.audio.isRunning)
        .animation(Theme.snappy, value: model.correctionLearningSuggestion)
    }

    private var modeMenu: some View {
        Menu {
            Picker("Writing mode", selection: Binding(
                get: { model.dictationMode },
                set: { model.dictationMode = $0 })) {
                ForEach(DictationMode.allCases) { mode in
                    Label(mode.rawValue, systemImage: mode.symbol).tag(mode)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label { Text(model.dictationMode.rawValue) } icon: { SymbolGlyph(model.dictationMode.symbol, size: Theme.iconS) }
                .font(.hkCaption.weight(.medium))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .padding(.horizontal, Theme.s3)
        .frame(height: Theme.chipHeight)
        .background(Theme.well, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: Theme.hairlineWidth))
        .disabled(isBusy)
        .help(modeDescription(model.dictationMode))
    }

    @ViewBuilder
    private var transcriptEditor: some View {
        if isBusy {
            FollowingScroll(text: model.transcriber.text) {
                Text(model.transcriber.text.isEmpty
                     ? (isFinishing ? "Finishing up…" : "Start talking…")
                     : model.transcriber.text)
                    .font(.hkReading)
                    .lineSpacing(Theme.readingLeading)
                    .foregroundStyle(model.transcriber.text.isEmpty ? Theme.ink3 : Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .textSelection(.enabled)
                    .accessibilityLabel("Live dictation transcript")
                    .accessibilityHint("Recognized words appear here as you speak.")
            }
            .frame(minHeight: Theme.editorShort, maxHeight: Theme.editorTall)
        } else {
            GrowingEditor(text: transcriptBinding, font: .hkReading, lineSpacing: Theme.readingLeading,
                          label: "Dictation transcript",
                          hint: "Edit the recognized text before inserting or copying it.")
        }
    }

    /// "Steady voice, night owl", with only the parts that have unlocked and have data.
    static func voiceSummary(_ profile: VoiceProfile) -> String? {
        var parts: [String] = []
        if let pace = profile.pace { parts.append("\(pace.rawValue) voice") }
        if profile.isUnlocked(.peakHours), let peak = profile.peakHours {
            parts.append(parts.isEmpty ? peak.timeOfDay.rawValue : peak.timeOfDay.rawValue.lowercased())
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    // MARK: History

    private func historySection(onEdit: @escaping (DictationHistoryEntry) -> Void) -> some View {
        // Grouping walks the whole history, so do it once per update, not once per day shown.
        let groups = groupedHistory
        // The dictation open at the top of the page isn't said twice, unless you search for it.
        let openEntry = hasText && !isBusy && historySearch.isEmpty ? model.currentDictationHistoryEntryID : nil
        return VStack(alignment: .leading, spacing: Theme.s3) {
            SectionTitle(groups.first.map { Self.dayTitle($0.day) } ?? "History") {
                if let first = groups.first { DayCount(count: first.entries.count) }
                if !model.dictationHistory.isEmpty {
                    if searching || !historySearch.isEmpty {
                        searchField.transition(.opacity.combined(with: .move(edge: .trailing)))
                    } else {
                        Button("Search", icon: .search) { searching = true }
                            .buttonStyle(IconButtonStyle())
                            .keyboardShortcut("f")
                            .help("Search history")
                    }
                }
                if !model.dictationHistory.isEmpty || model.dictationHistoryArchiveUnreadable {
                    Menu {
                        Button(!model.dictationHistoryArchiveUnreadable ? "Delete all dictations…" : "Remove unreadable archive…",
                               role: .destructive) { confirmClearHistory = true }
                    } label: {
                        Glyph(.more)
                    }
                    .menuStyle(.button)
                    .buttonStyle(IconButtonStyle())
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .disabled(!model.canClearDictationHistory)
                    .help(model.canClearDictationHistory
                          ? "History options" : "Stop dictation before clearing history")
                }
            }
            .animation(Theme.snappy, value: searching)

            if let message = model.dictationHistoryMessage {
                Text(message)
                    .font(.hkCaption)
                    .foregroundStyle(message.hasPrefix("Could not") || message.hasPrefix("This transcript")
                                     ? Theme.finishing : Theme.ink3)
                    .textSelection(.enabled)
            }

            if let deleted = model.deletedDictation {
                DeletedDictationBar(deleted: deleted)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if let cancelled = model.cancelledDictation {
                CancelledDictationRow(cancelled: cancelled, isLocked: isBusy)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if model.dictationHistory.isEmpty {
                emptyHistory
            } else if groups.isEmpty {
                EmptyState(icon: .search, title: "No matches",
                           message: "Nothing in your history matches “\(historySearch)”.")
            } else {
                ForEach(groups, id: \.day) { group in
                    VStack(alignment: .leading, spacing: Theme.s2) {
                        if group.day != groups.first?.day {
                            SectionTitle(Self.dayTitle(group.day)) { DayCount(count: group.entries.count) }
                                .padding(.top, Theme.s4)
                        }
                        let entries = group.entries.filter { $0.id != openEntry }
                        if entries.isEmpty {
                            Text("Open above.").font(.hkCaption).foregroundStyle(Theme.ink3)
                        }
                        LazyVStack(spacing: 0) {
                            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                                if index > 0 { RowDivider() }
                                HistoryRow(entry: entry, isLocked: isBusy, reader: reader, onEdit: { onEdit(entry) })
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                    }
                }
                .animation(Theme.gentle, value: model.dictationHistory.map(\.id))
            }
        }
    }

    /// Empty history: the same centred empty state as every other page's lists.
    private var emptyHistory: some View {
        EmptyState(icon: model.savesDictationHistory ? .clock : .lock,
                   title: model.savesDictationHistory ? "Not a word yet" : "History is off",
                   message: model.savesDictationHistory
                       ? "Each dictation is kept here on this Mac, grouped by day, ready to copy or edit again."
                       : "Turn it on to keep recent dictations on this Mac, ready to copy or edit again.") {
            if !model.savesDictationHistory {
                Button("Open data settings") {
                    UserDefaults.standard.set(SettingsView.Section.data.rawValue, forKey: "settingsSection")
                    withAnimation(Theme.snappy) { model.screen = .settings }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private var searchField: some View {
        SearchField(prompt: "Search history", text: $historySearch,
                    accessibilityLabel: "Search saved dictations", autofocus: true) {
            historySearch = ""
            searching = false
        }
    }

    private struct DayGroup {
        var day: Date
        var entries: [DictationHistoryEntry]
    }

    private var groupedHistory: [DayGroup] {
        let query = historySearch.trimmingCharacters(in: .whitespacesAndNewlines)
        let matching = query.isEmpty ? model.dictationHistory : model.dictationHistory.filter { entry in
            entry.text.localizedCaseInsensitiveContains(query) ||
                (entry.rawText?.localizedCaseInsensitiveContains(query) ?? false)
        }
        let calendar = Calendar.current
        let byDay = Dictionary(grouping: matching) { calendar.startOfDay(for: $0.createdAt) }
        return byDay.keys.sorted(by: >).map { day in
            let entries = (byDay[day] ?? []).sorted { $0.createdAt > $1.createdAt }
            return DayGroup(day: day, entries: entries)
        }
    }

    /// "Today", "Yesterday", "Tuesday, Nov 25", and with the year once it isn't this one.
    static func dayTitle(_ day: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(day, inSameDayAs: yesterday) { return "Yesterday" }
        let format = Date.FormatStyle.dateTime.weekday(.wide).month(.abbreviated).day()
        return calendar.isDate(day, equalTo: now, toGranularity: .year)
            ? day.formatted(format) : day.formatted(format.year())
    }

    private var transcriptBinding: Binding<String> {
        Binding(get: { model.transcriber.text }, set: { model.editCurrentDictation($0) })
    }

    private func modeDescription(_ mode: DictationMode) -> String {
        switch mode {
        case .automatic: "Picks Natural, Message, Email, or Code from the app in front when you start."
        case .natural: "Keeps the on-device transcript with your vocabulary, snippets, and optional spoken corrections."
        case .message: "Adds common message terms as recognition hints; “new line” becomes a line break."
        case .email: "Adds email terms as recognition hints; “new paragraph” starts a new paragraph."
        case .code: "Formats spoken programming tokens such as parentheses, underscores, arrows, and new lines."
        }
    }

    private var contextHintSummary: String {
        guard model.usesNearbyTextHints else { return "nearby hints off" }
        return model.usedNearbyTextHints ? "nearby terms used" : "no nearby terms available"
    }
}

/// How many dictations a day holds, beside its name.
private struct DayCount: View {
    var count: Int

    var body: some View {
        Text(count == 1 ? "1 dictation" : "\(count) dictations")
            .font(.hkCaption.monospacedDigit())
            .foregroundStyle(Theme.ink3)
            .contentTransition(.numericText(value: Double(count)))
    }
}

/// Home's band: how to dictate, in Dictator's serif voice, with the key itself set into the
/// sentence. While you dictate the line says what is happening, and the window's silk opens with
/// your voice behind it.
struct HomeStage: View {
    @Environment(AppModel.self) private var model
    var holds: Bool
    /// Something stops dictation from working; the notice on the sheet says what.
    var hasProblem = false

    private enum Phase: Equatable { case rest, waiting, live, working }

    private var phase: Phase {
        if model.audio.isRunning { return .live }
        if model.isStartingDictation || model.isStartingSelectedTextEdit { return .waiting }
        if model.isFinalizingDictation || model.transcriber.isFinalizing || model.isFinalizingSelectedTextEdit { return .working }
        return .rest
    }

    private var status: String {
        switch phase {
        case .live: "Listening on this Mac"
        case .waiting: "One moment"
        case .working: "Almost there"
        case .rest: Self.greeting() + (hasProblem ? "." : ". \(Wording.today())")
        }
    }

    private var line: String {
        switch phase {
        case .live: "Listening."
        case .waiting: "Opening the microphone…"
        case .working: Wording.writing
        case .rest: "\(verb) \(model.dictationShortcut.label) and talk."
        }
    }

    private var verb: String { model.dictationShortcut.usesFunctionKey || holds ? "Hold" : "Press" }

    private var detail: String {
        switch phase {
        case .live: holds ? "Let go to finish. Esc cancels." : "Press the shortcut again to finish. Esc cancels."
        case .waiting, .working: "Everything happens on this Mac."
        case .rest:
            model.dictationShortcut.usesFunctionKey
                ? "In any app. Double-press for hands-free. Nothing leaves this Mac."
                : holds ? "In any app. Let go to finish. Nothing leaves this Mac."
                : "In any app, and again to finish. Nothing leaves this Mac."
        }
    }

    /// "Good morning", from the clock on this Mac.
    static func greeting(now: Date = Date(), calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: now) {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        default: "Good evening"
        }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: Theme.s5) {
            VStack(alignment: .leading, spacing: 0) {
                StageStatus(text: status, isLit: !hasProblem || phase != .rest)
                headline
                    .padding(.top, Theme.s4)
                    .padding(.bottom, Theme.s3)
                Text(detail)
                    .font(.hkCallout)
                    .foregroundStyle(Theme.stageInk2)
                    .contentTransition(.opacity)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            recordButton
        }
        .animation(Theme.gentle, value: phase)
    }

    // MARK: Headline

    /// At rest the shortcut is drawn as real keys in the sentence; it steps down a size when the
    /// window is narrow or the shortcut is long.
    private var headline: some View {
        Group {
            if phase == .rest {
                ViewThatFits(in: .horizontal) {
                    sentence(size: Theme.headline)
                    sentence(size: Theme.headline * 0.82)
                    sentence(size: Theme.headline * 0.66)
                    sentence(size: Theme.headline * 0.48)
                }
            } else {
                Text(line)
                    .font(.display(Theme.headline))
                    .tracking(-Theme.headline * 0.024)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.opacity)
            }
        }
        .frame(height: Theme.headline * 1.2, alignment: .leading) // whatever size fits, nothing below moves
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line)
        .accessibilityAddTraits([.isHeader, .updatesFrequently])
        .accessibilityIdentifier("page.header")
    }

    private func sentence(size: CGFloat) -> some View {
        HStack(alignment: .center, spacing: size * 0.24) {
            Text(verb)
            HStack(spacing: size * 0.1) {
                ForEach(Array(KeycapShortcut.keys(in: model.dictationShortcut.label).enumerated()), id: \.offset) { _, key in
                    RaisedKey(glyph: key, size: size)
                }
            }
            Text("and talk.")
        }
        .font(.display(size))
        .tracking(-size * 0.024)
        .lineLimit(1)
        .fixedSize()
    }

    // MARK: Button

    private var recordButton: some View {
        Button {
            Task { await model.toggleDictation() }
        } label: {
            HStack(spacing: Theme.s2) {
                Glyph(phase == .live ? .stop : phase == .waiting ? .close : phase == .working ? .clock : .mic)
                    .contentTransition(.symbolEffect(.replace))
                Text(phase == .working ? "Transcribing" : phase == .live ? "Stop" : phase == .waiting ? "Cancel" : "Dictate")
                    .contentTransition(.interpolate)
            }
            .frame(minWidth: Theme.buttonMinWidth)
        }
        .buttonStyle(StageButtonStyle())
        .disabled(phase == .working)
        .help(phase == .live ? "Stop dictation" : phase == .waiting ? "Cancel dictation startup" : "Start dictation")
    }
}

/// Home's figures, down the right of the sheet: today, and everything on the record so far. From the
/// same ledger as Insights, which the column opens.
private struct RecordColumn: View {
    @Environment(AppModel.self) private var model
    @State private var hovering = false

    var body: some View {
        let ledger = model.usageLedger
        let streak = ledger.currentStreak()
        let today = ledger.days[UsageLedger.key(for: Date())]?.words ?? 0
        Button {
            withAnimation(Theme.snappy) { model.screen = .insights }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Theme.s1) {
                    Text("On the record").font(.hkCaption.weight(.medium)).foregroundStyle(Theme.signal)
                    Spacer(minLength: 0)
                    Glyph(.arrowRight, size: Theme.iconXS)
                        .foregroundStyle(Theme.signal)
                        .opacity(hovering ? 1 : 0)
                        .offset(x: hovering ? 0 : -Theme.s1)
                }
                .frame(minHeight: Theme.fieldHeight)
                .padding(.bottom, Theme.s2)
                figure(today == 1 ? "word today" : "words today", isFirst: true) { CountingNumber(value: today, delay: 0.15) }
                figure(streak == 1 ? "day in a row" : "days in a row") { CountingNumber(value: streak, delay: 0.23) }
                figure("words a minute") { CountingNumber(value: ledger.wordsPerMinute, delay: 0.31) }
                if let saved = VoiceProfile.timeSavedFigure(minutes: VoiceProfile.minutesSaved(ledger: ledger)) {
                    figure("saved over typing") { Text(saved) }
                        .help("Words at \(VoiceProfile.typingWordsPerMinute) wpm typing, minus the time you spent speaking")
                }
                figure(ledger.totalWords == 1 ? "word in all" : "words in all") { CountingNumber(value: ledger.totalWords, delay: 0.39) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Theme.snappy, value: hovering)
        .help("Open Insights")
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens Insights")
    }

    private func figure<Value: View>(_ label: String, isFirst: Bool = false, @ViewBuilder value: () -> Value) -> some View {
        VStack(alignment: .leading, spacing: Theme.s1) {
            value()
                .font(.hkFigureStrip)
                .tracking(-1)
                .foregroundStyle(Theme.ink)
            Text(label)
                .font(.hkCaption)
                .foregroundStyle(Theme.ink3)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.top, isFirst ? 0 : Theme.s3)
        .padding(.bottom, Theme.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { if !isFirst { RowDivider() } }
    }
}

/// One suggested next step, above the history: a plain sentence, one line of detail, a secondary
/// button and a dismiss. Nothing when every step is done or dismissed, so the stage's Dictate
/// button stays the page's one main action.
private struct NextStepRow: View {
    @Environment(AppModel.self) private var model
    @AppStorage("dismissedNextSteps") private var dismissedRaw = ""

    private struct Step {
        var id: String
        var title: String
        var detail: String
        var action: String
        var perform: (AppModel) -> Void
    }

    private var step: Step? {
        let dismissed = Set(dismissedRaw.split(separator: ",").map(String.init))
        let candidates: [Step] = [
            model.insertion.isEnabled ? nil : Step(
                id: "insertion", title: "Type straight into any app",
                detail: "Your words appear where your cursor is, with no copy and paste.",
                action: "Turn on typing") { model in
                    UserDefaults.standard.set(SettingsView.Section.insertion.rawValue, forKey: "settingsSection")
                    model.screen = .settings
                },
            !model.dictationToneSettings.tones.isEmpty ? nil : Step(
                id: "style", title: "Make Dictator sound like you",
                detail: "Casual in Messages, formal in Mail. Pick a style for each kind of app.",
                action: "Choose styles") { $0.screen = .style },
            !model.dictationTerms.isEmpty || !model.dictationSnippets.isEmpty ? nil : Step(
                id: "vocabulary", title: "Put words in Dictator’s mouth",
                detail: "Add names and jargon once. Recognition and spelling follow everywhere.",
                action: "Add words") { $0.screen = .personalization },
        ].compactMap { $0 }
        return candidates.first { !dismissed.contains($0.id) }
    }

    var body: some View {
        if let step {
            HStack(alignment: .center, spacing: Theme.s4) {
                VStack(alignment: .leading, spacing: Theme.s0) {
                    Text(step.title)
                        .font(.hkHeadline)
                        .foregroundStyle(Theme.ink)
                    Text(step.detail)
                        .font(.hkCallout)
                        .foregroundStyle(Theme.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Theme.s4)
                Button(step.action) { step.perform(model) }
                    .buttonStyle(SecondaryButtonStyle())
                Button("Dismiss", icon: .close) {
                    withAnimation(Theme.gentle) {
                        dismissedRaw = (dismissedRaw.isEmpty ? "" : dismissedRaw + ",") + step.id
                    }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(IconButtonStyle())
                .help("Hide this suggestion")
            }
            .card(padding: Theme.s4, style: .soft)
            .id(step.id)
            .transition(.opacity)
            .animation(Theme.gentle, value: step.id)
        }
    }
}

/// One saved dictation, set as a record: the time in the margin, what you said in the serif voice,
/// and under it the app it went into. Hovering offers Copy (turns into a check), Edit again, and ⋯
/// in a floating pill. A long one opens in place when clicked.
private struct HistoryRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var entry: DictationHistoryEntry
    var isLocked: Bool
    var reader: HistoryReader
    /// Opens the entry in the transcript editor and brings that into view.
    var onEdit: () -> Void

    @State private var isHovering = false
    /// Set a beat after the pointer settles on the row, so rows sliding under it while the page
    /// scrolls don't build and tear down their actions every few milliseconds.
    @State private var pillReady = false
    @State private var copied = false
    @State private var copyToken = 0
    @State private var expanded = false
    @State private var showsDiff = false
    @FocusState private var actionsFocused: Bool

    private var isReading: Bool { reader.speakingID == entry.id }
    private var isRetranscribing: Bool { model.retranscribingDictationID == entry.id }
    private var showsActions: Bool { pillReady || isReading || copied || actionsFocused }
    /// Long dictations show three lines; a click opens the rest.
    private var isLong: Bool { entry.text.count > 260 || entry.text.filter(\.isNewline).count > 2 }
    /// The row opens with a firm spring; with Reduce Motion it just changes.
    private var expandAnimation: Animation? {
        reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.86)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.s4) {
            Text(entry.createdAt.formatted(date: .omitted, time: .shortened))
                .font(.hkCaption.monospacedDigit())
                .foregroundStyle(Theme.ink3)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: Theme.timeMargin, alignment: .leading)
            VStack(alignment: .leading, spacing: Theme.s2) {
                entryText
                metaLine
            }
        }
        .padding(.vertical, Theme.s4 + Theme.s1)
        .hoverFill(isHovering)
        .overlay(alignment: .topTrailing) {
            // Built only while shown: a menu, buttons and a shadow in every row of a long history
            // made the list slow to scroll.
            if showsActions {
                actionPill.padding(Theme.s2).transition(.opacity)
            }
        }
        .animation(Theme.fade, value: showsActions)
        .task(id: isHovering) {
            if isHovering {
                try? await Task.sleep(for: .milliseconds(120))
                if !Task.isCancelled { pillReady = true }
            } else {
                pillReady = false
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering in withAnimation(Theme.fade) { isHovering = hovering } }
        .contextMenu { menuItems }
        .sheet(isPresented: $showsDiff) {
            HistoryDiffSheet(entry: entry)
                .environment(model)
        }
        .accessibilityElement(children: .contain)
        // The buttons only show on hover, so VoiceOver gets them as actions.
        .accessibilityActions {
            if isLong { Button(expanded ? "Show less" : "Show full text", action: toggleExpanded) }
            Button("Copy") { model.copyDictation(entry) }
            if !isLocked { Button("Edit again", action: onEdit) }
            Button("Delete") { model.deleteDictation(entry) }
        }
    }

    @ViewBuilder
    private var entryText: some View {
        let text = Text(entry.text)
            .font(.hkRecord)
            .lineSpacing(Theme.readingLeading)
            .lineLimit(isLong && !expanded ? 3 : nil)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        // A collapsed long row takes the click to open; once open its text can be selected.
        if isLong && !expanded {
            text.onTapGesture { toggleExpanded() }
        } else {
            text.textSelection(.enabled)
        }
    }

    private var metaLine: some View {
        HStack(spacing: Theme.s2) {
            AppTile(appName: entry.appName, size: Theme.appTileSmall)
            Text(entry.metaLine)
                .font(.hkMeta.monospacedDigit())
                .foregroundStyle(Theme.ink3)
            if entry.cleanedText != nil {
                Button {
                    showsDiff = true
                } label: {
                    Text("Cleanup undone")
                        .font(.hkMeta.weight(.medium))
                        .foregroundStyle(Theme.ink2)
                }
                .buttonStyle(.plain)
                .help("Compare with the cleaned-up text")
            } else if let raw = entry.rawText, raw != entry.text {
                Button {
                    showsDiff = true
                } label: {
                    Text("Cleaned")
                        .font(.hkMeta.weight(.medium))
                        .foregroundStyle(Theme.ink2)
                        .underline(true, color: Theme.hairline)
                }
                .buttonStyle(.plain)
                .help("View word diff against original recognition")
            }
            if isRetranscribing {
                ProgressView().controlSize(.mini)
                Text("Re-transcribing…").font(.hkMeta).foregroundStyle(Theme.ink2)
            }
            if isLong {
                Button(action: toggleExpanded) {
                    HStack(spacing: Theme.s0) {
                        Text(expanded ? "Show less" : "Show more")
                        Glyph(.chevronDown, size: Theme.iconXS)
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                }
                .font(.hkMeta.weight(.medium))
                .foregroundStyle(Theme.ink2)
                .buttonStyle(.plain)
                .accessibilityLabel(expanded ? "Show less text" : "Show full text")
            }
        }
    }

    private func toggleExpanded() {
        withAnimation(expandAnimation) { expanded.toggle() }
    }

    /// The floating capsule over the row's top right. It fades and slides in on hover, each
    /// button a beat after the one before.
    private var actionPill: some View {
        HStack(spacing: 0) {
            action(copied ? "Copied" : "Copy", copied ? .check : .copy, order: 0) {
                model.copyDictation(entry)
                copyToken += 1
                let current = copyToken
                withAnimation(Theme.snappy) { copied = true }
                AccessibilityNotification.Announcement("Copied").post()
                Task {
                    try? await Task.sleep(for: .seconds(Motion.confirmHold))
                    if current == copyToken {
                        withAnimation(Theme.snappy) { copied = false }
                    }
                }
            }
            .foregroundStyle(copied ? Theme.signal : Theme.ink2)
            action("Edit again", .edit, order: 1, perform: onEdit)
                .disabled(isLocked)
            Menu { menuItems } label: { Glyph(.more) }
                .menuStyle(.button)
                .buttonStyle(IconButtonStyle())
                .menuIndicator(.hidden)
                .fixedSize()
                .help("More")
                .opacity(showsActions ? 1 : 0)
                .animation(Theme.snappy.delay(showsActions ? 2 * 0.03 : 0), value: showsActions)
        }
        .focused($actionsFocused)
        .padding(Theme.s0)
        .background(Theme.card, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: Theme.hairlineWidth))
        .shadow(color: .black.opacity(0.06), radius: Theme.figureGap, y: Theme.s0)
        .opacity(showsActions ? 1 : 0)
        .offset(x: showsActions ? 0 : Theme.figureGap)
        .animation(Theme.fade, value: showsActions)
        .allowsHitTesting(showsActions)
    }

    /// The ⋯ menu, also the right-click menu.
    @ViewBuilder
    private var menuItems: some View {
        if entry.cleanedText != nil {
            Button("Redo cleanup", systemImage: "arrow.uturn.forward") { model.toggleCleanup(entry) }
                .disabled(isLocked)
        } else if entry.undoingCleanup() != nil {
            Button("Undo cleanup", systemImage: "arrow.uturn.backward") { model.toggleCleanup(entry) }
                .disabled(isLocked)
        }
        stateButton("Paste again", systemImage: "text.insert", state: model.pasteAgainState(for: entry)) {
            Task { await model.pasteDictationAgain(entry) }
        }
        stateButton("Re-transcribe with \(model.retranscribeEngine(for: entry)?.title ?? "the other engine")",
                    systemImage: "waveform", state: model.retranscribeState(for: entry)) {
            Task { await model.retranscribeDictation(entry) }
        }
        Button("Edit again", systemImage: "pencil", action: onEdit)
            .disabled(isLocked)
        Divider()
        Button(isReading ? "Stop reading" : "Read aloud", systemImage: isReading ? "stop.fill" : "speaker.wave.2") {
            reader.toggle(entry)
        }
        if let raw = entry.rawText, raw != entry.text {
            Button("View changes", systemImage: "doc.text.magnifyingglass") {
                showsDiff = true
            }
            Button("Copy original recognition", systemImage: "doc.on.clipboard") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(raw, forType: .string)
                AccessibilityNotification.Announcement("Copied original recognition").post()
            }
        }
        Button("Transform this dictation", systemImage: "wand.and.stars") {
            model.restoreDictation(entry)
            model.screen = .transforms
        }
        .disabled(isLocked)
        Button("Add a word to Vocabulary…", systemImage: "character.book.closed") {
            model.wantsNewVocabularyWord = true
            withAnimation(Theme.snappy) { model.screen = .personalization }
        }
        Divider()
        Button("Delete", systemImage: "trash", role: .destructive) {
            reader.stop(entry)
            withAnimation(reduceMotion ? nil : Theme.gentle) { model.deleteDictation(entry) }
        }
        .disabled(isRetranscribing)
    }

    /// A menu item that is left out, runs, or shows why it can't run as its greyed-out title.
    @ViewBuilder
    private func stateButton(_ title: String, systemImage: String, state: DictationHistoryActionState,
                             perform: @escaping () -> Void) -> some View {
        switch state {
        case .hidden: EmptyView()
        case .available: Button(title, systemImage: systemImage, action: perform)
        case .unavailable(let reason): Button(reason, systemImage: systemImage) {}.disabled(true)
        }
    }

    private func action(_ title: String, _ icon: HushIcon, order: Int, perform: @escaping () -> Void) -> some View {
        Button(title, icon: icon, action: perform)
            .buttonStyle(IconButtonStyle())
            .contentTransition(.symbolEffect(.replace))
            .help(title)
            .opacity(showsActions ? 1 : 0)
            .scaleEffect(showsActions ? 1 : 0.7)
            .animation(Theme.snappy.delay(showsActions ? Double(order) * 0.03 : 0), value: showsActions)
    }
}

/// "Dictation deleted · Undo", shown for a few seconds after a History delete.
private struct DeletedDictationBar: View {
    @Environment(AppModel.self) private var model
    var deleted: DeletedDictation

    var body: some View {
        UndoBar(message: "Dictation deleted", hint: "Put this dictation back",
                onUndo: { model.undoDeleteDictation() },
                onExpire: { model.expireDeletedDictation(deleted.entry.id) })
            .id(deleted.entry.id)
    }
}

/// Reads one saved dictation aloud with the system voice, so you can hear what was typed.
/// Dictator keeps no audio of past dictations on disk, so this is the "play" Wispr offers.
@Observable
final class HistoryReader: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var speakingID: UUID?
    @ObservationIgnored private lazy var synthesizer: AVSpeechSynthesizer = {
        let synthesizer = AVSpeechSynthesizer()
        synthesizer.delegate = self
        return synthesizer
    }()

    func toggle(_ entry: DictationHistoryEntry) {
        if speakingID == entry.id { stop(); return }
        synthesizer.stopSpeaking(at: .immediate)
        speakingID = entry.id
        synthesizer.speak(AVSpeechUtterance(string: entry.text))
    }

    func stop(_ entry: DictationHistoryEntry? = nil) {
        guard entry == nil || entry?.id == speakingID else { return }
        if speakingID != nil { synthesizer.stopSpeaking(at: .immediate) }
        speakingID = nil
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { self.speakingID = nil }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { if !synthesizer.isSpeaking { self.speakingID = nil } }
    }
}

/// The last cancelled dictation, offered back like Wispr's "dismissed, Recover" row. The audio
/// only lives in memory for this session.
private struct CancelledDictationRow: View {
    @Environment(AppModel.self) private var model
    var cancelled: CancelledDictation
    var isLocked: Bool

    var body: some View {
        HStack(alignment: .center, spacing: Theme.s4) {
            Text(cancelled.cancelledAt, style: .time)
                .font(.hkSubhead)
                .foregroundStyle(Theme.ink2)
                .frame(width: Theme.timeColumn, alignment: .leading)
            VStack(alignment: .leading, spacing: Theme.s0) {
                Text("You cancelled a \(cancelled.durationLabel) dictation\(cancelled.appName.map { " in \($0)" } ?? "").")
                    .font(.hkBody)
                    .foregroundStyle(Theme.ink2)
                Text("Kept in memory until you quit Dictator. Nothing was typed or saved.")
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink3)
            }
            Spacer(minLength: Theme.s2)
            Button("Restore to Dictator", icon: .undo) {
                Task { await model.recoverCancelledDictation() }
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(isLocked)
            .help("Transcribe it on this Mac and add it to History. It will not type into another app.")
            Button("Discard", icon: .close) { withAnimation(Theme.snappy) { model.discardCancelledDictation() } }
                .buttonStyle(IconButtonStyle())
                .help("Forget this recording")
        }
        .padding(.horizontal, Theme.s4)
        .padding(.vertical, Theme.s3)
        .frame(minHeight: Theme.listRow)
        .background(Theme.well, in: RoundedRectangle(cornerRadius: Theme.r2, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.r2, style: .continuous)
            .strokeBorder(Theme.hairline, style: StrokeStyle(lineWidth: Theme.hairlineWidth, dash: [4, 3])))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Cancelled dictation, \(cancelled.durationLabel)")
    }
}

/// An Apple-grade word diff sheet comparing raw spoken speech against the cleaned transcript.
private struct HistoryDiffSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var entry: DictationHistoryEntry
    @State private var copiedRaw = false

    private var rawText: String {
        entry.cleanedText != nil ? entry.text : (entry.rawText ?? entry.text)
    }

    private var finalText: String {
        entry.cleanedText ?? entry.text
    }

    private struct DiffSegment: Identifiable {
        let id = UUID()
        let text: String
        let kind: Kind
        enum Kind { case unchanged, deleted, inserted }
    }

    private var segments: [DiffSegment] {
        let rawTokens = VoiceProfile.tokens(rawText)
        let finalTokens = VoiceProfile.tokens(finalText)
        let gaps = VoiceProfile.gaps(rawTokens.map { $0.lowercased() }, finalTokens.map { $0.lowercased() })

        var result: [DiffSegment] = []
        var rawIdx = 0
        var finalIdx = 0

        for gap in gaps {
            let commonRawEnd = gap.deleted.first ?? rawTokens.count
            let commonFinalEnd = gap.inserted.first ?? finalTokens.count
            while rawIdx < commonRawEnd && finalIdx < commonFinalEnd {
                result.append(DiffSegment(text: finalTokens[finalIdx], kind: .unchanged))
                rawIdx += 1
                finalIdx += 1
            }
            for idx in gap.deleted {
                result.append(DiffSegment(text: rawTokens[idx], kind: .deleted))
            }
            rawIdx = (gap.deleted.last ?? (rawIdx - 1)) + 1
            for idx in gap.inserted {
                result.append(DiffSegment(text: finalTokens[idx], kind: .inserted))
            }
            finalIdx = (gap.inserted.last ?? (finalIdx - 1)) + 1
        }
        while finalIdx < finalTokens.count {
            result.append(DiffSegment(text: finalTokens[finalIdx], kind: .unchanged))
            finalIdx += 1
        }
        return result
    }

    private var diffContent: Text {
        var combined = Text("")
        for (index, segment) in segments.enumerated() {
            let space = index > 0 ? " " : ""
            switch segment.kind {
            case .unchanged:
                combined = combined + Text(space + segment.text).foregroundStyle(Theme.ink)
            case .deleted:
                combined = combined + Text(space + segment.text).strikethrough(true, color: Theme.ink3).foregroundStyle(Theme.ink3)
            case .inserted:
                combined = combined + Text(space + segment.text).foregroundStyle(Theme.signal).bold()
            }
        }
        return combined
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s5) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Theme.s1) {
                    HStack(spacing: Theme.s2) {
                        Glyph(.sparkle, size: Theme.iconL)
                            .foregroundStyle(Theme.signal)
                        Text("Cleanup changes")
                            .font(.hkSheetTitle)
                    }
                    Text("What you said, and what Dictator changed before typing it. All on this Mac.")
                        .font(.hkCallout)
                        .foregroundStyle(Theme.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Theme.s4)
                Button("Close", icon: .close) { dismiss() }
                    .buttonStyle(IconButtonStyle())
                    .keyboardShortcut(.cancelAction)
            }

            VStack(alignment: .leading, spacing: Theme.s3) {
                ScrollView {
                    diffContent
                        .font(.hkBody)
                        .lineSpacing(Theme.leading)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .textSelection(.enabled)
                        .padding(Theme.s4)
                }
                .frame(minHeight: Theme.editorShortMax, maxHeight: Theme.editorTall)
                .background(Theme.well, in: RoundedRectangle(cornerRadius: Theme.r2, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.r2, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: Theme.hairlineWidth))

                HStack(spacing: Theme.s4) {
                    Text("Struck out").strikethrough(true, color: Theme.ink3).foregroundStyle(Theme.ink3)
                    Text("Written instead").foregroundStyle(Theme.signal).bold()
                    Text("Kept").foregroundStyle(Theme.ink)
                }
                .font(.hkCaption)
                .padding(.horizontal, Theme.s1)
            }

            HStack(spacing: Theme.s2) {
                if entry.cleanedText != nil {
                    Button("Redo cleanup", icon: .undo) {
                        model.toggleCleanup(entry)
                        dismiss()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                } else if entry.undoingCleanup() != nil {
                    Button("Undo cleanup", icon: .undo) {
                        model.toggleCleanup(entry)
                        dismiss()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                Button(copiedRaw ? "Copied" : "Copy original", icon: copiedRaw ? .check : .copy) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(rawText, forType: .string)
                    copiedRaw = true
                    AccessibilityNotification.Announcement("Copied raw transcript").post()
                    Task {
                        try? await Task.sleep(for: .seconds(Motion.confirmHold))
                        copiedRaw = false
                    }
                }
                .buttonStyle(SecondaryButtonStyle())

                Spacer()

                Button("Done") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .frame(minWidth: Theme.buttonMinWidth)
            }
        }
        .padding(Theme.cardPaddingL)
        .frame(width: Theme.sheetWidth)
        .background(Theme.sheet)
    }
}
