import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct FileTranscriptionView: View {
    @Environment(AppModel.self) private var model
    @State private var exportMessage: String?
    @State private var historySearch = ""
    @State private var pendingSaveTask: Task<Void, Never>?
    @State private var confirmClearHistory = false
    @State private var confirmRemoveWhisperModel = false
    @State private var isDropTargeted = false
    /// What the last drop came to, when it wasn't simply one recording.
    @State private var dropNote: String?
    /// A transcript just deleted, and whether it was the one open, for Undo.
    @State private var deleted: (session: FileTranscriptionSession, wasOpen: Bool)?

    private var workspace: FileTranscriptionWorkspace { model.fileTranscriptionWorkspace }
    private var transcription: LocalFileTranscriber { model.fileTranscriber }
    private var whisper: WhisperKitFileTranscriber { model.whisperFileTranscriber }
    private var historySessions: [FileTranscriptionSession] { model.fileTranscriptionSessions }
    private var parakeet: ParakeetFileTranscriber { model.parakeetFileTranscriber }
    private var isBusy: Bool {
        transcription.isTranscribing || whisper.isTranscribing || whisper.isDownloading || parakeet.isTranscribing || workspace.isQueueRunning
    }
    private var canTranscribeWithSelectedEngine: Bool {
        switch workspace.engine {
        case .parakeet: model.parakeet.isDownloaded
        case .apple: true
        case .whisperKit: model.whisperFileTranscriber.selectedModelIsDownloaded
        }
    }
    /// A running queue takes more files; one transcription on its own does not.
    private var canAcceptFiles: Bool { workspace.isQueueRunning || !isBusy }
    private var currentText: String {
        switch workspace.engine { case .parakeet: parakeet.text; case .apple: transcription.text; case .whisperKit: whisper.text }
    }
    private var currentCues: [SubtitleCue] {
        switch workspace.engine { case .parakeet: parakeet.cues; case .apple: transcription.cues; case .whisperKit: whisper.cues }
    }
    private var currentStatus: String? {
        switch workspace.engine { case .parakeet: parakeet.status; case .apple: transcription.status; case .whisperKit: whisper.status }
    }
    private var currentError: String? {
        switch workspace.engine { case .parakeet: parakeet.error; case .apple: transcription.error; case .whisperKit: whisper.error }
    }
    private var filteredSessions: [FileTranscriptionSession] {
        let query = historySearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return historySessions }
        return historySessions.filter {
            $0.sourceName.localizedCaseInsensitiveContains(query) ||
                $0.text.localizedCaseInsensitiveContains(query) ||
                $0.engine.rawValue.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        HubPage(.files) {
            dropZone.reveal(0)
        } content: {
            SheetScroll {
                if !workspace.queue.isEmpty { queueCard }
                engineBar
                if !currentText.isEmpty { transcript }
                recentSessions
            }
        }
        // The whole page takes a file; the band says so.
        .dropDestination(for: URL.self) { urls, _ in
            guard canAcceptFiles else { return false }
            let recordings = urls.filter(Self.isRecording)
            guard !recordings.isEmpty else {
                dropNote = "That isn’t a recording. Audio and video files work."
                return false
            }
            guard handlePickedOrDroppedURLs(recordings) else { return false }
            let skipped = urls.count - recordings.count
            dropNote = skipped == 0 ? nil : "Left out \(skipped) file\(skipped == 1 ? "" : "s") that isn’t a recording."
            return true
        } isTargeted: { isDropTargeted = $0 && canAcceptFiles }
        .onAppear {
            if workspace.engine == .parakeet, !model.parakeet.isDownloaded, currentText.isEmpty, !isBusy {
                workspace.engine = .apple
            }
        }
        .onChange(of: currentText) { _, _ in scheduleSessionSave() }
        .task(id: model.wantsFileChooser) {
            guard model.wantsFileChooser else { return }
            model.wantsFileChooser = false
            if !isBusy { chooseFile() }
        }
        .onDisappear {
            pendingSaveTask?.cancel()
            if !isBusy { persistActiveSession() }
        }
        .confirmationDialog(!model.fileTranscriptionHistoryArchiveUnreadable
                            ? "Delete all saved file transcripts?" : "Remove unreadable transcript archive?",
                            isPresented: $confirmClearHistory,
                            titleVisibility: .visible) {
            Button(!model.fileTranscriptionHistoryArchiveUnreadable ? "Delete transcripts" : "Remove archive",
                   role: .destructive) { clearHistory() }
        } message: {
            if let recoveryCopyURL = model.fileTranscriptionHistoryRecoveryCopyURL {
                Text("Dictator kept a recovery copy at \(recoveryCopyURL.path). Removing the unreadable file lets new transcripts save normally.")
            } else if model.fileTranscriptionHistoryArchiveUnreadable {
                Text("Dictator could not make a recovery copy. The original file remains in place until you remove it.")
            } else {
                Text("This removes Dictator’s saved transcript text and subtitle cues from this Mac. Original audio files are not stored here. Any transcription already running can still be exported, but will not be added back to history.")
            }
        }
    }

    private var engineDetail: String {
        switch workspace.engine {
        case .parakeet:
            model.parakeet.isDownloaded
                ? "The same engine as dictation. English only, text without subtitle timing."
                : model.parakeet.phase == .notDownloaded
                    ? "Accurate, English only. \(model.parakeet.statusDescription)"
                    : model.parakeet.statusDescription
        case .apple: "Built into macOS. Nothing to download."
        case .whisperKit: "Downloads a model once, then runs offline."
        }
    }

    /// Parakeet's download, offered here so the page doesn't send you to Settings for it.
    @ViewBuilder
    private var parakeetSetup: some View {
        if model.parakeet.phase == .downloading {
            ProgressView(value: model.parakeet.downloadFraction)
                .tint(Theme.signal)
                .frame(width: Theme.meterWidth)
                .accessibilityLabel("Downloading the Parakeet model")
            Button("Cancel") { model.parakeet.cancelDownload() }
                .buttonStyle(SecondaryButtonStyle())
        } else if model.parakeet.phase != .warmingUp {
            Button("Download") { model.parakeet.download() }
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var transcriptBinding: Binding<String> {
        Binding(get: { currentText }, set: {
            switch workspace.engine {
            case .parakeet: parakeet.replaceText($0)
            case .apple: transcription.replaceText($0)
            case .whisperKit: whisper.replaceText($0)
            }
        })
    }

    // MARK: Drop zone

    /// The band is the drop zone. Its outline lights up for a file held over the page, and the
    /// window's silk works while one is being transcribed.
    private var dropZone: some View {
        let sourceName = workspace.selectedURL?.lastPathComponent ?? workspace.activeSourceName
        return HStack(alignment: .bottom, spacing: Theme.s5) {
            VStack(alignment: .leading, spacing: Theme.s2) {
                Text("Files")
                    .font(.hkCallout.weight(.medium))
                    .foregroundStyle(Theme.stageInk2)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("page.header")
                Text(isDropTargeted ? "Let go to add it." : sourceName ?? "Drop a recording.")
                    .font(sourceName == nil || isDropTargeted ? .hkStageLine : .hkPageTitle)
                    .tracking(-1.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                    .truncationMode(.middle)
                    .contentTransition(.opacity)
                Group {
                    if let error = currentError {
                        Label(error, icon: .warning).foregroundStyle(Theme.stageAlert)
                    } else {
                        Text(bandDetail)
                            .foregroundStyle(Theme.stageInk2)
                    }
                }
                .font(.hkCallout)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            HStack(spacing: Theme.s2) { sourceActions }
                .fixedSize()
        }
        .padding(.horizontal, Theme.s5 + Theme.s1)
        .padding(.bottom, Theme.s5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .background {
            let shape = RoundedRectangle(cornerRadius: Theme.r1, style: .continuous)
            shape.fill(Theme.heroGlow.opacity(isDropTargeted ? 0.14 : 0))
                .overlay(shape.strokeBorder(isDropTargeted ? Theme.heroGlow : Theme.stageInk.opacity(0.28),
                                            style: StrokeStyle(lineWidth: Theme.selectedStroke,
                                                               dash: isDropTargeted ? [] : Theme.dash)))
        }
        .padding(.top, Theme.toolbarHeight + Theme.s4)
        .animation(Theme.fade, value: isDropTargeted)
    }

    @ViewBuilder
    private var sourceActions: some View {
        if workspace.engine == .apple && transcription.isTranscribing {
            Button("Cancel") { transcription.cancel() }
                .buttonStyle(StageGhostButtonStyle())
        } else if workspace.engine == .parakeet && parakeet.isTranscribing {
            Button("Cancel") { parakeet.cancel() }
                .buttonStyle(StageGhostButtonStyle())
        } else if workspace.engine == .whisperKit && whisper.isTranscribing {
            Button("Cancel") { whisper.cancelTranscription() }
                .buttonStyle(StageGhostButtonStyle())
                .disabled(whisper.status == "Cancelling transcription…")
        } else if workspace.selectedURL == nil || !currentText.isEmpty {
            // Nothing chosen yet, or this one is done: the next file is the next step.
            Button(currentText.isEmpty ? "Choose file…" : "Choose another…", icon: .folder) { chooseFile() }
                .buttonStyle(StageButtonStyle())
                .disabled(isBusy)
        } else {
            Button("Choose another…", icon: .folder) { chooseFile() }
                .buttonStyle(StageGhostButtonStyle())
                .disabled(isBusy)
            Button("Transcribe", icon: .waveform, action: startTranscription)
                .buttonStyle(StageButtonStyle())
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(isBusy || needsModel)
                .help(needsModel ? "Download the speech model below first" : "Turn this recording into text (⌘↩)")
        }
    }

    /// The chosen engine can't run until its model is on this Mac.
    private var needsModel: Bool {
        switch workspace.engine {
        case .parakeet: !model.parakeet.isDownloaded
        case .whisperKit: !whisper.selectedModelIsDownloaded
        case .apple: false
        }
    }

    /// The line under the headline: what is happening, or what to do next.
    private var bandDetail: String {
        if isBusy, let currentStatus { return currentStatus }
        if let dropNote { return dropNote }
        guard workspace.selectedURL == nil || !currentText.isEmpty else {
            return needsModel ? "Ready once the speech model below is downloaded." : "Ready to transcribe on this Mac."
        }
        return currentStatus ?? "Get text and subtitles, made on this Mac. M4A, MP3, WAV, MOV — one file or a batch."
    }

    /// Audio and video. A file macOS knows as something else is turned away at the drop.
    private static func isRecording(_ url: URL) -> Bool {
        guard url.isFileURL else { return false }
        guard let type = UTType(filenameExtension: url.pathExtension), !type.isDynamic else { return !url.hasDirectoryPath }
        return type.conforms(to: .audiovisualContent)
    }

    // MARK: Engine

    /// Who does the transcribing, in one line, and under it what that means.
    private var engineBar: some View {
        @Bindable var whisper = model.whisperFileTranscriber
        let isLocked = isBusy || !currentText.isEmpty
        return VStack(alignment: .leading, spacing: Theme.s3) {
            HStack(spacing: Theme.s2) {
                MenuPicker(selection: Binding(get: { workspace.engine }, set: { workspace.engine = $0 }),
                           options: FileTranscriptionEngine.allCases.map { ($0, $0.rawValue) },
                           width: Theme.menuWidthCompact)
                    .disabled(isLocked)
                    .accessibilityLabel("Speech engine")
                switch workspace.engine {
                case .parakeet:
                    // English is all it speaks, so there is nothing to choose.
                    if !isLocked, !model.parakeet.isDownloaded { parakeetSetup }
                case .apple:
                    LanguageButton(selection: Binding(get: { model.dictationLanguage },
                                                      set: { model.dictationLanguage = $0 }))
                        .disabled(isBusy)
                case .whisperKit:
                    MenuPicker(selection: $whisper.selectedLanguage,
                               options: WhisperKitLanguage.options.map { ($0.identifier, $0.name) },
                               width: Theme.menuWidthCompact)
                        .disabled(isBusy)
                        .accessibilityLabel("Language")
                    MenuPicker(selection: $whisper.selectedVariant,
                               options: WhisperModelVariant.allCases.map { ($0, $0.title) },
                               width: Theme.menuWidthCompact)
                        .disabled(isBusy)
                        .accessibilityLabel("Model")
                    if whisper.selectedModelIsDownloaded {
                        Button("Remove model") { confirmRemoveWhisperModel = true }
                            .buttonStyle(DestructiveButtonStyle())
                            .disabled(isBusy)
                            .confirmationDialog("Remove \(whisper.selectedVariant.rawValue) WhisperKit model?",
                                                isPresented: $confirmRemoveWhisperModel, titleVisibility: .visible) {
                                Button("Remove model", role: .destructive) { whisper.removeSelectedModel() }
                                Button("Cancel", role: .cancel) {}
                            } message: {
                                Text("You can download it again later from Files.")
                            }
                    } else if !whisper.isDownloading {
                        Button("Download") { whisper.downloadSelectedModel() }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(isBusy)
                    }
                }
                Spacer(minLength: 0)
            }
            if workspace.engine == .whisperKit, whisper.isDownloading {
                HStack(spacing: Theme.s3) {
                    ProgressView(value: whisper.downloadProgress)
                        .tint(Theme.signal)
                        .accessibilityLabel("Downloading local speech model")
                    Text(whisper.downloadProgressDescription)
                        .font(.hkCaption.monospacedDigit())
                        .foregroundStyle(Theme.ink2)
                    Button("Cancel") { whisper.cancelDownload() }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(whisper.status == "Cancelling model download…")
                }
            }
            Text(!currentText.isEmpty && !isBusy
                 ? "Close the open transcript to use another engine. It stays in Transcripts."
                 : engineDetail)
                .font(.hkCaption)
                .foregroundStyle(Theme.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .reveal(1)
    }

    // MARK: Transcript

    private var transcript: some View {
        VStack(alignment: .leading, spacing: Theme.s4) {
            SectionTitle(workspace.activeSourceName ?? "Transcript") {
                Text(workspace.engine == .parakeet ? "No subtitle timing with Parakeet"
                     : currentCues.count == 1 ? "1 timed segment" : "\(currentCues.count) timed segments")
                    .font(.hkMeta.monospacedDigit())
                    .foregroundStyle(Theme.ink3)
                if !isBusy {
                    Button("Close transcript", icon: .close) { clearTranscript() }
                        .buttonStyle(IconButtonStyle())
                        .help("Put the open transcript away. It stays in Transcripts.")
                }
            }
            GrowingEditor(text: transcriptBinding, font: .hkRecord, lineSpacing: Theme.readingLeading,
                          label: "File transcript",
                          hint: "Edit the transcript. Subtitle exports keep the original wording and timing; Save text includes your edits.")
                .disabled(isBusy)
            HStack(spacing: Theme.s2) {
                Button("Save text…", icon: .download) { save(content: currentText, fileExtension: "txt", type: .plainText) }
                    .buttonStyle(PrimaryButtonStyle())
                CopyButton {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(currentText, forType: .string)
                }
                .disabled(isBusy)
                Button("SRT") { save(content: SubtitleFormatter.srt(currentCues), fileExtension: "srt", type: UTType(filenameExtension: "srt") ?? .plainText) }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(currentCues.isEmpty)
                    .help(currentCues.isEmpty ? "This transcript has no subtitle timing" : "Export SRT subtitles")
                Button("WebVTT") { save(content: SubtitleFormatter.vtt(currentCues), fileExtension: "vtt", type: UTType(filenameExtension: "vtt") ?? .plainText) }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(currentCues.isEmpty)
                    .help(currentCues.isEmpty ? "This transcript has no subtitle timing" : "Export WebVTT subtitles")
                Text(exportMessage ?? (currentCues.isEmpty
                     ? "Edits save as you type."
                     : "Subtitles keep the original wording and timing."))
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink3)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, Theme.s1)
            }
        }
        .padding(.top, Theme.s5)
        .overlay(alignment: .top) { RowDivider() }
        .transition(.opacity)
    }

    // MARK: Batch queue

    private var queueCard: some View {
        let completedCount = workspace.queue.filter {
            if case .completed = $0.status { return true }
            return false
        }.count
        let hasQueued = workspace.queue.contains { $0.status == .queued }
        let hasFinished = workspace.queue.contains {
            switch $0.status {
            case .completed, .failed: true
            case .queued, .transcribing: false
            }
        }

        return PageSection("Batch queue") {
            HStack(spacing: Theme.s2) {
                Text("\(completedCount)/\(workspace.queue.count)")
                    .font(.hkMeta.monospacedDigit())
                    .foregroundStyle(Theme.ink3)
                if workspace.isQueueRunning {
                    Button("Stop queue") { model.cancelFileQueue() }
                        .buttonStyle(SecondaryButtonStyle())
                } else if hasQueued {
                    Button("Start queue", icon: .play) { model.startFileTranscriptionQueue() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!canTranscribeWithSelectedEngine || isBusy)
                }
                if hasFinished {
                    Button("Clear finished") { model.clearCompletedFileQueue() }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
        } content: {
            ListGroup {
                ForEach(workspace.queue) { item in
                    ListRow {
                        VStack(alignment: .leading, spacing: Theme.s0) {
                            Text(item.fileName)
                                .font(.hkRowTitle)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            queueStatusView(for: item.status)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } actions: {
                        queueRowActions(for: item)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func queueStatusView(for status: FileTranscriptionQueueItem.Status) -> some View {
        switch status {
        case .queued:
            Text("Queued")
                .font(.hkCaption)
                .foregroundStyle(Theme.ink3)
        case .transcribing:
            Text(currentStatus ?? "Transcribing…")
                .font(.hkCaption)
                .foregroundStyle(Theme.signal)
                .lineLimit(1)
        case .completed:
            Text("Completed")
                .font(.hkCaption)
                .foregroundStyle(Theme.signal)
        case .failed(let message):
            Label(message, icon: .warning)
                .font(.hkCaption)
                .foregroundStyle(Theme.danger)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func queueRowActions(for item: FileTranscriptionQueueItem) -> some View {
        switch item.status {
        case .queued:
            Button("Remove \(item.fileName)", icon: .close) { model.removeFileQueueItem(item.id) }
                .buttonStyle(IconButtonStyle())
                .help("Remove from queue")
        case .transcribing:
            EmptyView()
        case .completed(let sessionID):
            if let session = historySessions.first(where: { $0.id == sessionID }) {
                Button("Open", icon: .document) { restore(session) }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(isBusy)
            }
            Button("Remove \(item.fileName)", icon: .close) { model.removeFileQueueItem(item.id) }
                .buttonStyle(IconButtonStyle())
                .help("Remove from queue")
        case .failed:
            Button("Retry", icon: .refresh) { model.retryFileQueueItem(item.id) }
                .buttonStyle(IconButtonStyle())
                .disabled(!canTranscribeWithSelectedEngine || isBusy)
                .help("Retry transcription")
            Button("Remove \(item.fileName)", icon: .close) { model.removeFileQueueItem(item.id) }
                .buttonStyle(IconButtonStyle())
                .help("Remove from queue")
        }
    }

    // MARK: Transcripts

    private var recentSessions: some View {
        PageSection("Transcripts") {
            if !historySessions.isEmpty {
                SearchField(prompt: "Search", text: $historySearch,
                            accessibilityLabel: "Search file transcripts")
            }
            if !historySessions.isEmpty || model.fileTranscriptionHistoryArchiveUnreadable {
                Menu {
                    Button(!model.fileTranscriptionHistoryArchiveUnreadable ? "Delete all…" : "Remove unreadable archive…",
                           role: .destructive) { confirmClearHistory = true }
                        .disabled(isBusy)
                } label: {
                    Glyph(.more)
                }
                .menuStyle(.button)
                .buttonStyle(IconButtonStyle())
                .menuIndicator(.hidden)
                .fixedSize()
                .help("More")
            }
        } content: {
            if let message = model.fileTranscriptionHistoryMessage {
                let failed = model.fileTranscriptionHistoryArchiveUnreadable || message.hasPrefix("Couldn’t")
                Label(message, icon: failed ? .warning : .info)
                    .font(.hkCaption).foregroundStyle(failed ? Theme.danger : Theme.ink2)
            }
            if let deleted {
                UndoBar(message: "“\(deleted.session.sourceName)” deleted", hint: "Put this transcript back",
                        onUndo: { undoDelete() }, onExpire: { self.deleted = nil })
                    .id(deleted.session.id)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            if filteredSessions.isEmpty {
                EmptyState(icon: historySearch.isEmpty ? .clock : .search,
                           title: historySearch.isEmpty ? "Nothing on the record yet" : "No matches",
                           message: historySearch.isEmpty ? "Finished transcripts stay here, on this Mac."
                               : "Search by file name or words in the transcript.")
            } else {
                ListGroup {
                    ForEach(filteredSessions) { session in sessionRow(session) }
                }
            }
        }
    }

    /// The day in the margin, the recording's name, how it opens, and how long it runs.
    private func sessionRow(_ session: FileTranscriptionSession) -> some View {
        ListRow {
            Button { restore(session) } label: {
                HStack(alignment: .firstTextBaseline, spacing: Theme.s4) {
                    Text(session.createdAt.formatted(.dateTime.day().month(.abbreviated)))
                        .font(.hkCaption.monospacedDigit())
                        .foregroundStyle(Theme.ink3)
                        .lineLimit(1)
                        .frame(width: Theme.timeMargin, alignment: .leading)
                        .help(session.createdAt.formatted(date: .complete, time: .shortened))
                    VStack(alignment: .leading, spacing: Theme.s1) {
                        Text(session.sourceName)
                            .font(.hkRecord)
                            .foregroundStyle(session.id == workspace.activeSessionID ? Theme.signal : Theme.ink)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(session.text).font(.hkCallout).foregroundStyle(Theme.ink2).lineLimit(1)
                    }
                    Spacer(minLength: Theme.s2)
                    if let last = session.cues.last {
                        Text(MeetingDigest.lengthLabel(last.start + last.duration))
                            .font(.hkCaption.monospacedDigit())
                            .foregroundStyle(Theme.ink3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Open this transcript")
        } actions: {
            Button("Delete \(session.sourceName)", icon: .trash) { delete(session) }
                .buttonStyle(IconButtonStyle())
                .disabled(isBusy)
                .help("Delete")
        }
        .contextMenu {
            Button("Open", systemImage: "doc.text") { restore(session) }
            Button("Copy text", systemImage: "doc.on.doc") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(session.text, forType: .string)
            }
            Divider()
            Button("Delete", systemImage: "trash", role: .destructive) { delete(session) }
        }
        .accessibilityAction(named: "Delete") { delete(session) }
    }

    private func startTranscription() {
        guard let selectedURL = workspace.selectedURL else { return }
        guard persistActiveSession() else { return }
        pendingSaveTask?.cancel()
        let sessionID = UUID()
        workspace.activeSessionID = sessionID
        workspace.activeSourceName = selectedURL.lastPathComponent
        switch workspace.engine {
        case .parakeet: workspace.activeLanguageIdentifier = "en"
        case .apple: workspace.activeLanguageIdentifier = model.dictationLanguage
        case .whisperKit: workspace.activeLanguageIdentifier = whisper.selectedLanguage
        }
        workspace.activeModelVariant = workspace.engine == .whisperKit ? whisper.selectedVariant.rawValue : nil
        let languageIdentifier = workspace.activeLanguageIdentifier
        exportMessage = nil

        if workspace.engine == .parakeet {
            parakeet.transcribe(file: selectedURL, engine: model.parakeet,
                                vocabulary: model.fileTranscriptionVocabulary, sessionID: sessionID)
        } else if workspace.engine == .apple {
            Task {
                await transcription.transcribe(file: selectedURL, localeIdentifier: languageIdentifier,
                                               sessionID: sessionID)
                persistActiveSession()
            }
        } else {
            whisper.transcribe(file: selectedURL, languageIdentifier: languageIdentifier,
                               vocabularyHints: model.fileTranscriptionVocabulary,
                               sessionID: sessionID)
        }
    }

    private func scheduleSessionSave() {
        guard !isBusy, workspace.activeSessionID != nil else { return }
        pendingSaveTask?.cancel()
        pendingSaveTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            persistActiveSession()
        }
    }

    @discardableResult
    private func persistActiveSession(switchingTo targetSessionID: UUID? = nil) -> Bool {
        pendingSaveTask?.cancel()
        guard let session = FileTranscriptionSessionSnapshot.make(
            activeSessionID: workspace.activeSessionID, switchingTo: targetSessionID,
            sourceName: workspace.activeSourceName ?? workspace.selectedURL?.lastPathComponent ?? "Audio transcript",
            engine: workspace.engine, languageIdentifier: workspace.activeLanguageIdentifier,
            modelVariant: workspace.activeModelVariant, text: currentText, cues: currentCues) else { return true }
        return model.saveFileTranscriptionSession(session)
    }

    private func restore(_ session: FileTranscriptionSession) {
        guard !isBusy, workspace.activeSessionID != session.id else { return }
        guard persistActiveSession(switchingTo: session.id) else { return }
        workspace.engine = session.engine
        workspace.selectedURL = nil
        workspace.activeSessionID = session.id
        workspace.activeSourceName = session.sourceName
        workspace.activeLanguageIdentifier = session.languageIdentifier
        workspace.activeModelVariant = session.modelVariant
        exportMessage = "Restored. The audio file itself isn’t kept."
        if session.engine == .parakeet {
            parakeet.restore(session)
        } else if session.engine == .apple {
            transcription.restore(session)
        } else {
            whisper.restore(session)
        }
    }

    private func delete(_ session: FileTranscriptionSession) {
        let isOpen = workspace.activeSessionID == session.id
        // Edits still waiting for autosave go with the deletion, so Undo brings them back too.
        if isOpen, !isBusy { persistActiveSession() }
        let current = historySessions.first { $0.id == session.id } ?? session
        withAnimation(Theme.gentle) {
            guard model.deleteFileTranscriptionSession(current) else { return }
            deleted = (current, isOpen && !isBusy)
            if isOpen {
                workspace.activeSessionID = nil
                if !isBusy { resetTranscript() }
            }
        }
    }

    private func undoDelete() {
        guard let deleted, model.saveFileTranscriptionSession(deleted.session) else { return }
        self.deleted = nil
        if deleted.wasOpen, currentText.isEmpty { restore(deleted.session) }
    }

    /// Puts the open transcript away, keeping any chosen file, so another engine can have a go at
    /// it. Nothing is lost: the transcript is saved to Recent first.
    private func clearTranscript() {
        guard !isBusy, persistActiveSession() else { return }
        withAnimation(Theme.gentle) { resetTranscript() }
    }

    private func resetTranscript() {
        pendingSaveTask?.cancel()
        workspace.activeSessionID = nil
        workspace.activeSourceName = nil
        workspace.activeLanguageIdentifier = ""
        workspace.activeModelVariant = nil
        exportMessage = nil
        transcription.clear()
        whisper.clear()
        parakeet.clear()
    }

    private func clearHistory() {
        if model.clearFileTranscriptionHistory() {
            workspace.activeSessionID = nil
        }
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio, .movie, .quickTimeMovie, .mpeg4Movie]
        panel.allowsOtherFileTypes = true
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.prompt = "Choose Recordings"
        if panel.runModal() == .OK {
            _ = handlePickedOrDroppedURLs(panel.urls)
        }
    }

    @discardableResult
    private func handlePickedOrDroppedURLs(_ urls: [URL]) -> Bool {
        var validFiles: [URL] = []
        var sawDirectory = false
        for url in urls where url.isFileURL {
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            if isDirectory {
                sawDirectory = true
            } else {
                validFiles.append(url)
            }
        }
        guard !validFiles.isEmpty else {
            if sawDirectory {
                exportMessage = "Drop audio or video files, not folders."
            }
            return false
        }
        if !workspace.isQueueRunning && workspace.queue.isEmpty && validFiles.count == 1 {
            guard !isBusy else { return false }
            selectFile(validFiles[0])
            return true
        }
        if !isBusy {
            guard persistActiveSession() else { return false }
            pendingSaveTask?.cancel()
            transcription.clear()
            whisper.clear()
            parakeet.clear()
        }
        let canAutoStart = canTranscribeWithSelectedEngine && !isBusy
        model.enqueueFileTranscriptions(validFiles, autoStart: canAutoStart)
        if !canAutoStart && !isBusy {
            exportMessage = "Queued \(validFiles.count) files. Download the selected model before starting."
        } else {
            exportMessage = nil
        }
        return true
    }

    private func selectFile(_ url: URL) {
        guard url.isFileURL, !isBusy else { return }
        dropNote = nil
        FileTranscriptionSourceSwitchGate.run(
            saveCurrentSession: { persistActiveSession() },
            switchSource: {
                resetTranscript()
                        workspace.selectedURL = url
            })
    }

    private func save(content: String, fileExtension: String, type: UTType) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [type]
        let sourceName = workspace.selectedURL?.lastPathComponent ?? workspace.activeSourceName ?? "Dictator-transcript"
        let sourceStem = URL(fileURLWithPath: sourceName).deletingPathExtension().lastPathComponent
        panel.nameFieldStringValue = sourceStem + ".\(fileExtension)"
        panel.prompt = "Export"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try Data(content.utf8).write(to: url, options: .atomic)
            exportMessage = "Saved \(url.lastPathComponent)."
        } catch {
            exportMessage = "Export failed: \(error.localizedDescription)"
        }
    }
}
