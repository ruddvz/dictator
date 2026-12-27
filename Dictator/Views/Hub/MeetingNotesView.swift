import SwiftUI
import UniformTypeIdentifiers

private struct MeetingNoteDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

struct MeetingNotesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.hubWindow) private var window
    /// While recording, whether the words being said are open, or an earlier note is.
    @State private var showsLive = true
    /// The note whose transcript was opened or closed by hand. Otherwise it is open only when there
    /// is no summary to read instead.
    @State private var transcriptChoice: (note: UUID, isOpen: Bool)?
    @State private var searchText = ""
    @State private var pendingDeleteID: UUID?
    @State private var confirmRemoveUnreadableArchive = false
    @State private var confirmDiscardRecoveredDraft = false
    @State private var confirmRemoveUnreadableDraft = false
    @State private var exportDocument: MeetingNoteDocument?
    @State private var exportFilename = "Dictator Meeting Notes"
    @State private var isExporting = false
    @State private var speakerRenameNoteID: UUID?
    @State private var speakerOldLabel = ""
    @State private var speakerNewLabel = ""

    private var service: MeetingNotesService { model.meetingNotes }
    private var selectedNote: MeetingNote? {
        guard let note = service.notes.first(where: { $0.id == service.selectedNoteID }),
              filteredNotes.contains(where: { $0.id == note.id }) else { return nil }
        return note
    }
    private var filteredNotes: [MeetingNote] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return service.notes }
        return service.notes.filter {
            $0.title.localizedCaseInsensitiveContains(query) ||
            $0.transcript.localizedCaseInsensitiveContains(query) ||
            $0.summary.localizedCaseInsensitiveContains(query) ||
            $0.actionItems.localizedCaseInsensitiveContains(query)
        }
    }

    private var isLive: Bool { service.isCapturing || service.isFinalizing }

    var body: some View {
        HubPage(.meetings, fillsWidth: true) {
            recorder
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                if service.recoveredDraft != nil || service.message != nil {
                    notices
                        .padding(.horizontal, Theme.pageGutter)
                        .padding(.top, Theme.sheetTop)
                }
                if hasNoNotesYet {
                    // One empty state, not one per column.
                    EmptyState(icon: .meetings, title: "No minutes taken yet",
                               message: "Start a meeting and its transcript, summary and action items land here.")
                        .frame(maxHeight: .infinity)
                } else {
                    HStack(alignment: .top, spacing: 0) {
                        if !service.notes.isEmpty {
                            rail.frame(width: Theme.railWidth)
                            ColumnRule()
                        }
                        detail.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                }
            }
        }
        .onChange(of: service.isCapturing) { _, isCapturing in
            if isCapturing { showsLive = true }
        }
        .fileExporter(isPresented: $isExporting, document: exportDocument,
                      contentType: .plainText, defaultFilename: exportFilename) { result in
            if case .failure(let error) = result {
                service.setMessage("Export failed: \(error.localizedDescription)")
            }
            exportDocument = nil
        }
        .confirmationDialog("Delete this meeting note?", isPresented: Binding(
            get: { pendingDeleteID != nil }, set: { if !$0 { pendingDeleteID = nil } }),
            titleVisibility: .visible) {
            Button("Delete meeting note", role: .destructive) {
                if let pendingDeleteID { service.deleteNote(pendingDeleteID) }
                pendingDeleteID = nil
            }
            Button("Cancel", role: .cancel) { pendingDeleteID = nil }
        } message: {
            Text("This removes the transcript and generated notes from Dictator on this Mac.")
        }
        .confirmationDialog("Remove unreadable meeting notes archive?",
                            isPresented: $confirmRemoveUnreadableArchive,
                            titleVisibility: .visible) {
            Button("Remove archive", role: .destructive) { service.removeUnreadableArchive() }
            Button("Cancel", role: .cancel) { confirmRemoveUnreadableArchive = false }
        } message: {
            if let recoveryCopyURL = service.recoveryCopyURL {
                Text("Dictator kept a recovery copy at \(recoveryCopyURL.path). Removing this unreadable file lets new meeting notes save normally.")
            } else {
                Text("Dictator could not make a recovery copy. The original file remains in place until you remove it.")
            }
        }
        .confirmationDialog("Discard this interrupted meeting transcript?",
                            isPresented: $confirmDiscardRecoveredDraft,
                            titleVisibility: .visible) {
            Button("Discard transcript", role: .destructive) { service.discardInterruptedMeetingDraft() }
            Button("Keep transcript", role: .cancel) { confirmDiscardRecoveredDraft = false }
        } message: {
            Text("This removes the locally recovered transcript from this Mac. Meeting audio was not saved.")
        }
        .confirmationDialog("Remove unreadable meeting draft?",
                            isPresented: $confirmRemoveUnreadableDraft,
                            titleVisibility: .visible) {
            Button("Remove draft", role: .destructive) { service.removeUnreadableDraftArchive() }
            Button("Cancel", role: .cancel) { confirmRemoveUnreadableDraft = false }
        } message: {
            if let recoveryCopyURL = service.draftRecoveryCopyURL {
                Text("Dictator kept a recovery copy at \(recoveryCopyURL.path). Removing this unreadable draft lets a new meeting start.")
            } else {
                Text("Dictator could not make a recovery copy. The original draft file remains until you remove it.")
            }
        }
        .onAppear {
            service.transforms = model.localTransformService
            if service.selectedNoteID == nil { service.select(service.notes.first?.id) }
        }
        .sheet(isPresented: Binding(
            get: { speakerRenameNoteID != nil },
            set: { if !$0 { speakerRenameNoteID = nil } })) {
            speakerRenameSheet
        }
        .onChange(of: searchText) { _, _ in
            if selectedNote == nil {
                service.select(filteredNotes.first?.id)
            }
        }
    }

    // MARK: Recorder

    /// The band is the recorder. At rest it offers a source and Start; while capturing, the clock
    /// runs in large serif figures and the window's silk moves with the meeting.
    @ViewBuilder
    private var recorder: some View {
        @Bindable var meeting = service
        if service.isCapturing {
            HStack(alignment: .bottom, spacing: Theme.s5) {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    StageStatus(text: captureStatusTitle)
                        .accessibilityIdentifier("page.header")
                    // The clock ticks on its own, so the notes below don't redraw with it.
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(MeetingDigest.clock(context.date.timeIntervalSince(service.activeMeetingStartedAt ?? context.date)))
                    }
                    .font(.hkClock.monospacedDigit())
                    .tracking(-3.5)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityLabel("Meeting length")
                }
                Spacer(minLength: 0)
                Button("Stop and save", icon: .stop) { service.stop(presentsResult: false) }
                    .buttonStyle(StageButtonStyle())
            }
        } else if service.isFinalizing {
            StageHeader("Saving the transcript", subtitle: "Finishing on this Mac.") {
                ProgressView().controlSize(.small)
            }
        } else if service.isStarting {
            StageHeader("Getting ready", subtitle: "Preparing speech recognition on this Mac.") {
                Button("Cancel", icon: .close) { service.cancelStarting() }
                    .buttonStyle(StageGhostButtonStyle())
            }
        } else {
            StageHeader("Meeting notes", subtitle: "You talk, Dictator takes the minutes. " + audioSourceDescription) {
                MenuPicker(selection: $meeting.audioSource,
                           options: MeetingAudioSource.allCases.map { ($0, $0.rawValue) },
                           width: Theme.menuWidthCompact)
                    .accessibilityLabel("What to record")
                Button("Start", icon: .record, action: startMeeting)
                    .buttonStyle(StageButtonStyle())
                    .disabled(model.captureGate.owner != nil || service.hasPendingDraftRecovery)
                    .help(service.hasPendingDraftRecovery
                          ? "Save or discard the recovered transcript before starting"
                          : model.captureGate.owner != nil ? "Finish the current recording first"
                          : "Record and transcribe a meeting on this Mac")
            }
        }
    }

    // MARK: Notices

    private var notices: some View {
        VStack(alignment: .leading, spacing: Theme.s4) {
            if let draft = service.recoveredDraft { interruptedDraftCard(draft) }
            if let message = service.message {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    Label(message, icon: .warning)
                        .font(.hkCallout)
                        .foregroundStyle(Theme.finishing)
                        .fixedSize(horizontal: false, vertical: true)
                    if service.archiveUnreadable {
                        Button("Remove unreadable archive…") { confirmRemoveUnreadableArchive = true }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    if service.draftArchiveUnreadable {
                        Button("Remove unreadable meeting draft…") { confirmRemoveUnreadableDraft = true }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                }
            }
        }
        .frame(maxWidth: Theme.homeWidth, alignment: .leading)
    }

    private func interruptedDraftCard(_ draft: MeetingNotesDraft) -> some View {
        VStack(alignment: .leading, spacing: Theme.stackGap) {
            Label("Recovered unfinished meeting", icon: .undo)
                .font(.hkTitle3)
            Text("Partial transcript from \(draft.audioSource.rawValue.lowercased()), started \(draft.startedAt.formatted(date: .abbreviated, time: .shortened)), \(MeetingDigest.lengthLabel(draft.duration).lowercased()) long. Audio was not saved.")
                .font(.hkCallout)
                .foregroundStyle(Theme.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Text(draft.transcript)
                .font(.hkBody)
                .lineLimit(5)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, Theme.s3)
                .overlay(alignment: .leading) {
                    Rectangle().fill(Theme.signalEdge).frame(width: Theme.ruleWidth)
                }
            HStack {
                Spacer()
                Button("Discard…", icon: .trash) { confirmDiscardRecoveredDraft = true }
                    .buttonStyle(SecondaryButtonStyle())
                Button("Save recovered transcript", icon: .download) {
                    service.recoverInterruptedMeetingDraft()
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .card(padding: Theme.cardPaddingL, style: .soft)
    }

    private var hasNoNotesYet: Bool {
        service.notes.isEmpty && !isLive
    }

    // MARK: Minutes

    private var rail: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            Text("Minutes")
                .font(.hkCaption.weight(.medium))
                .foregroundStyle(Theme.ink3)
                .padding(.horizontal, Theme.s3)
                .accessibilityAddTraits(.isHeader)
            // Search is offered once there is more than a screen could show at a glance.
            if service.notes.count > 4 || !searchText.isEmpty {
                SearchField(prompt: "Search notes", text: $searchText, width: nil,
                            accessibilityLabel: "Search meeting notes",
                            onClose: searchText.isEmpty ? nil : { searchText = "" })
                    .padding(.horizontal, Theme.s1)
            }
            ScrollView {
                LazyVStack(spacing: Theme.s0) {
                    if isLive {
                        RailRow(isSelected: showsLive) { showsLive = true } content: { _ in
                            railLabel(service.isFinalizing ? "Saving…" : "Being said now", detail: captureStatusTitle)
                        }
                    }
                    ForEach(filteredNotes) { note in
                        RailRow(isSelected: !(isLive && showsLive) && service.selectedNoteID == note.id) {
                            showsLive = false
                            service.select(note.id)
                        } content: { _ in
                            railLabel(note.title.isEmpty ? "Untitled meeting" : note.title,
                                      detail: "\(Self.day(note.createdAt)), \(MeetingDigest.lengthLabel(note.duration).lowercased())")
                        }
                        .help(note.createdAt.formatted(date: .complete, time: .shortened))
                        .contextMenu { noteActions(note) }
                        .accessibilityAction(named: "Delete") { pendingDeleteID = note.id }
                    }
                }
                .padding(.bottom, Theme.s5)
            }
            .scrollIndicators(.never)
            .overlay(alignment: .top) {
                if filteredNotes.isEmpty, !searchText.isEmpty {
                    Text("No notes match “\(searchText)”.")
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink3)
                        .padding(Theme.s3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.leading, Theme.pageGutter - Theme.s3)
        .padding(.trailing, Theme.s4)
        .padding(.top, Theme.sheetTop - Theme.s1)
    }

    private func railLabel(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.s0) {
            Text(title).font(.hkDisplayS).foregroundStyle(Theme.ink)
            Text(detail).font(.hkCaption).foregroundStyle(Theme.ink3)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    /// "Today", "Yesterday", "12 Nov".
    private static func day(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }

    @ViewBuilder
    private var detail: some View {
        if isLive && showsLive {
            liveTranscript
        } else if let note = selectedNote {
            document(note).id(note.id)
        } else {
            EmptyState(icon: searchText.isEmpty ? .document : .search,
                       title: searchText.isEmpty ? "Pick a note" : "No matches",
                       message: searchText.isEmpty ? "Your minutes are on the left." : "Try another word, or clear the search.")
                .frame(maxHeight: .infinity)
        }
    }

    private var liveTranscript: some View {
        let words = service.transcriber.text
        return FollowingScroll(text: words) {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Text(words.isEmpty ? "Listening…" : words)
                    .font(.hkReading)
                    .lineSpacing(Theme.readingLeading)
                    .foregroundStyle(words.isEmpty ? Theme.ink3 : Theme.ink)
                    .textSelection(.enabled)
                Text("Audio is never written to disk.")
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink3)
            }
            .frame(maxWidth: Theme.pageWidth, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(.horizontal, Theme.pageGutter)
            .padding(.top, Theme.sheetTop)
            .padding(.bottom, Theme.s6)
        }
    }

    // MARK: Document

    /// The minutes set as a page to read, where every word can still be edited.
    private func document(_ note: MeetingNote) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s6) {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    HStack(spacing: Theme.s2) {
                        Text("\(note.createdAt.formatted(date: .long, time: .shortened)), \(MeetingDigest.lengthLabel(note.duration).lowercased())")
                            .font(.hkCaption.monospacedDigit())
                            .foregroundStyle(Theme.ink3)
                        Spacer(minLength: Theme.s1)
                        Menu { noteActions(note) } label: { Glyph(.more) }
                            .menuStyle(.button)
                            .buttonStyle(IconButtonStyle())
                            .menuIndicator(.hidden)
                            .fixedSize()
                            .help("Export, copy or delete this note")
                            .accessibilityLabel("Actions for this note")
                    }
                    TextField("Untitled meeting", text: binding(for: note, keyPath: \.title), axis: .vertical)
                        .font(.hkDocTitle)
                        .tracking(-1.3)
                        .textFieldStyle(.plain)
                        .accessibilityLabel("Meeting title")
                }

                noteSection("Summary", text: binding(for: note, keyPath: \.summary), font: .hkReading,
                            lineSpacing: Theme.readingLeading, empty: "A few lines on what was decided.",
                            action: "Draft summary") {
                    await service.generateSummary(for: note.id, with: model.localTransformService)
                }
                noteSection("Action items", text: binding(for: note, keyPath: \.actionItems), font: .hkBody,
                            lineSpacing: Theme.readingLeading, empty: "Who does what, next.",
                            action: "Find action items") {
                    await service.generateActionItems(for: note.id, with: model.localTransformService)
                }
                if !model.localTransformService.modelIsAvailable {
                    Label(model.localTransformService.availabilityMessage, icon: .info)
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                transcriptSection(note)
            }
            .frame(maxWidth: Theme.pageWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.pageGutter)
            .padding(.top, Theme.sheetTop - Theme.s1)
            .padding(.bottom, Theme.s7)
        }
        .scrollIndicators(.automatic)
    }

    private func noteSection(_ title: String, text: Binding<String>, font: Font, lineSpacing: CGFloat, empty: String,
                             action: String, run: @escaping () async -> Void) -> some View {
        VStack(alignment: .leading, spacing: Theme.s2) {
            HStack(spacing: Theme.s2) {
                Text(title)
                    .font(.hkCallout.weight(.medium))
                    .foregroundStyle(Theme.signal)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Theme.s2)
                if service.isGenerating { ProgressView().controlSize(.small).accessibilityLabel("Working") }
                Button(action, icon: .sparkle) { Task { await run() } }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(!canGenerate || model.localTransformService.isTransforming)
                    .help(text.wrappedValue.isEmpty ? "Written from the transcript, on this Mac"
                          : "Writes it again from the transcript and replaces what is here")
            }
            .frame(minHeight: Theme.controlHeight)
            GrowingEditor(text: text, font: font, lineSpacing: lineSpacing, minHeight: Theme.fieldHeight,
                          placeholder: empty, label: title,
                          hint: "Edit this part of the note.")
                .disabled(service.isGenerating)
        }
        .padding(.top, Theme.s4)
        .overlay(alignment: .top) { RowDivider() }
    }

    private func transcriptSection(_ note: MeetingNote) -> some View {
        let isOpen = transcriptChoice?.note == note.id ? transcriptChoice?.isOpen == true
            : note.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: Theme.s4) {
            HStack(spacing: Theme.s2) {
                Button {
                    withAnimation(Theme.gentle) { transcriptChoice = (note.id, !isOpen) }
                } label: {
                    HStack(spacing: Theme.s2) {
                        Glyph(.chevronDown, size: Theme.iconS).rotationEffect(.degrees(isOpen ? 0 : -90))
                        Text(isOpen ? "Transcript" : "Read the transcript")
                    }
                    .font(.hkCallout.weight(.medium))
                    .foregroundStyle(Theme.signal)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Transcript")
                .accessibilityValue(isOpen ? "Shown" : "Hidden")
                if window.width >= Theme.narrowWindow {
                    Text("\(MeetingDigest.wordCount(note.transcript).formatted()) words")
                        .font(.hkMeta.monospacedDigit())
                        .foregroundStyle(Theme.ink3)
                }
                Spacer(minLength: Theme.s2)
                CopyButton { model.copyMeetingNote(note.id) }
                Button("Export…", icon: .share) { model.exportMeetingNote(note.id) }
                    .buttonStyle(SecondaryButtonStyle())
                    .help("Save the whole note as a Markdown file")
            }
            if isOpen {
                GrowingEditor(text: binding(for: note, keyPath: \.transcript), font: .hkBody,
                              lineSpacing: Theme.readingLeading, minHeight: Theme.editorShort,
                              placeholder: "Nothing was heard.", label: "Transcript",
                              hint: "Edit the transcript.")
                    .disabled(service.isGenerating)
                    .transition(.opacity)
            }
        }
        .padding(.top, Theme.s4)
        .overlay(alignment: .top) { RowDivider() }
    }

    @ViewBuilder
    private func noteActions(_ note: MeetingNote) -> some View {
        Button("Copy as Markdown", systemImage: "doc.on.doc") {
            model.copyMeetingNote(note.id)
            AccessibilityNotification.Announcement("Copied meeting note as Markdown").post()
        }
        Button("Export as Markdown…", systemImage: "doc.richtext") { model.exportMeetingNote(note.id) }
        Button("Export transcript only…", systemImage: "doc.text") { beginExport(note.transcript, title: note.title) }
        Divider()
        let hasNoTranscript = note.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        Button("Rename speaker…", systemImage: "pencil") { beginSpeakerRename(for: note) }
            .disabled(hasNoTranscript || service.isGenerating)
        if MeetingSpeakerFormatter.detectedSpeakers(in: note.transcript).isEmpty {
            Button("Format speaker turns", systemImage: "list.bullet") { formatSpeakerTurns(for: note) }
                .disabled(hasNoTranscript || service.isGenerating)
        }
        Divider()
        Button("Delete meeting note…", systemImage: "trash", role: .destructive) { pendingDeleteID = note.id }
    }

    private var canGenerate: Bool {
        guard let selectedNote else { return false }
        return !selectedNote.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !service.isCapturing && !service.isFinalizing && !service.isGenerating &&
            model.localTransformService.modelIsAvailable
    }

    private var captureStatusTitle: String {
        switch service.activeAudioSource {
        case .microphone: "Capturing microphone"
        case .systemAudio: "Capturing system audio"
        case .both: "Capturing both sides"
        case nil: "Capturing meeting audio"
        }
    }

    private var audioSourceDescription: String {
        switch service.audioSource {
        case .microphone:
            "Your microphone. Voices in your headphones may be missed."
        case .systemAudio:
            "Sound from apps on this Mac, without your microphone."
        case .both:
            "Your microphone and Mac audio together."
        }
    }

    private func startMeeting() {
        model.startMeeting()
    }

    private func beginSpeakerRename(for note: MeetingNote) {
        let detected = MeetingSpeakerFormatter.detectedSpeakers(in: note.transcript)
        speakerOldLabel = detected.first ?? "Speaker 1"
        speakerNewLabel = ""
        speakerRenameNoteID = note.id
    }

    private func formatSpeakerTurns(for note: MeetingNote) {
        var updated = note
        let formatted = MeetingSpeakerFormatter.formatSpeakerTurns(in: note.transcript)
        guard formatted != note.transcript else { return }
        updated.transcript = formatted
        service.updateNote(updated)
    }

    private func applySpeakerRename() {
        guard let noteID = speakerRenameNoteID,
              var note = service.notes.first(where: { $0.id == noteID }) else {
            speakerRenameNoteID = nil
            return
        }
        let renamed = MeetingSpeakerFormatter.renameSpeaker(in: note.transcript,
                                                            from: speakerOldLabel,
                                                            to: speakerNewLabel)
        if renamed != note.transcript {
            note.transcript = renamed
            service.updateNote(note)
        }
        speakerRenameNoteID = nil
    }

    @ViewBuilder
    private var speakerRenameSheet: some View {
        let targetNote = speakerRenameNoteID.flatMap { id in service.notes.first(where: { $0.id == id }) }
        let detected = targetNote.map { MeetingSpeakerFormatter.detectedSpeakers(in: $0.transcript) } ?? []
        let trimmedOld = speakerOldLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNew = speakerNewLabel.trimmingCharacters(in: .whitespacesAndNewlines)

        VStack(alignment: .leading, spacing: Theme.s4) {
            VStack(alignment: .leading, spacing: Theme.s1) {
                Text("Rename speaker")
                    .font(.hkTitle2)
                Text("Replace every matching leading speaker label across this transcript.")
                    .font(.hkCallout)
                    .foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !detected.isEmpty {
                VStack(alignment: .leading, spacing: Theme.s1) {
                    Text("Detected labels")
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink3)
                    ScrollView(.horizontal) {
                        HStack(spacing: Theme.s1) {
                            ForEach(detected, id: \.self) { label in
                                Button(label) { speakerOldLabel = label }
                                    .buttonStyle(SecondaryButtonStyle())
                            }
                        }
                    }
                    .scrollIndicators(.never)
                }
            }

            VStack(alignment: .leading, spacing: Theme.s2) {
                Text("Current label")
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink2)
                TextField("e.g. Speaker 1", text: $speakerOldLabel)
                    .textFieldStyle(.roundedBorder)

                Text("New name")
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink2)
                TextField("e.g. Sarah", text: $speakerNewLabel)
                    .textFieldStyle(.roundedBorder)
            }

            HStack {
                Spacer()
                Button("Cancel") { speakerRenameNoteID = nil }
                    .buttonStyle(SecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button("Rename") { applySpeakerRename() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(trimmedOld.isEmpty || trimmedNew.isEmpty || trimmedOld == trimmedNew)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Theme.cardPaddingL)
        .frame(width: 400)
    }

    private func binding<Value>(for note: MeetingNote, keyPath: WritableKeyPath<MeetingNote, Value>) -> Binding<Value> {
        Binding(
            get: { service.notes.first(where: { $0.id == note.id })?[keyPath: keyPath] ?? note[keyPath: keyPath] },
            set: { value in
                guard var updated = service.notes.first(where: { $0.id == note.id }) else { return }
                updated[keyPath: keyPath] = value
                service.updateNote(updated)
            })
    }

    private func beginExport(_ text: String, title: String) {
        exportFilename = title.replacingOccurrences(of: "/", with: "-")
        exportDocument = MeetingNoteDocument(text: text)
        isExporting = true
    }
}
