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
    @State private var searchText = ""
    @State private var pendingDeleteID: UUID?
    @State private var confirmRemoveUnreadableArchive = false
    @State private var confirmDiscardRecoveredDraft = false
    @State private var confirmRemoveUnreadableDraft = false
    @State private var exportDocument: MeetingNoteDocument?
    @State private var exportFilename = "Dictator Meeting Notes"
    @State private var isExporting = false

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

    var body: some View {
        PageColumn(maxWidth: Theme.homeWidth) {
            PageHeader(title: "Meeting notes",
                       subtitle: "You talk, Dictator takes the minutes. Transcript, summary and action items, on this Mac.")

            captureControls

            if let draft = service.recoveredDraft {
                interruptedDraftCard(draft)
            }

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

            if hasNoNotesYet {
                // One empty state, not one per column.
                EmptyState(icon: .meetings, title: "No minutes taken yet",
                           message: "Start a meeting and its transcript, summary and action items land here.")
                    .padding(.top, Theme.sectionGap)
                Spacer(minLength: 0)
            } else {
                HStack(alignment: .top, spacing: Theme.sectionGap) {
                    notesList
                        .frame(width: Theme.sideColumn)
                        .frame(maxHeight: .infinity, alignment: .top)
                    detail
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .frame(minHeight: Theme.notesMinHeight, maxHeight: .infinity)
            }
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
        .onChange(of: searchText) { _, _ in
            if selectedNote == nil {
                service.select(filteredNotes.first?.id)
            }
        }
    }

    /// The page's stage: the recorder. At rest it offers a source and Start; while capturing, the
    /// clock runs in large serif figures and the silk moves with the meeting.
    private var captureControls: some View {
        @Bindable var meeting = service
        return HStack(spacing: Theme.s4) {
            VStack(alignment: .leading, spacing: Theme.s1) {
                if service.isCapturing {
                    StageStatus(text: captureStatusTitle)
                    // The clock ticks on its own, so the notes below don't redraw with it.
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(MeetingDigest.clock(context.date.timeIntervalSince(service.activeMeetingStartedAt ?? context.date)))
                    }
                    .font(.hkClock.monospacedDigit())
                    .tracking(-1.8)
                    .accessibilityLabel("Meeting length")
                } else if service.isFinalizing || service.isStarting {
                    stageTitle(service.isFinalizing ? "Saving the transcript" : "Getting ready",
                               detail: service.isFinalizing ? "Finishing on this Mac…" : "Preparing local speech recognition…")
                } else {
                    stageTitle("Start a meeting", detail: audioSourceDescription)
                }
            }
            .frame(minHeight: Theme.recorderHeight, alignment: .leading)
            Spacer(minLength: Theme.s4)
            if service.isCapturing {
                Button("Stop and save", icon: .stop) { service.stop(presentsResult: false) }
                    .buttonStyle(StageButtonStyle())
            } else if service.isFinalizing {
                ProgressView().controlSize(.small)
            } else if service.isStarting {
                Button("Cancel", icon: .close) { service.cancelStarting() }
                    .buttonStyle(StageButtonStyle())
            } else {
                MenuPicker(selection: $meeting.audioSource,
                           options: MeetingAudioSource.allCases.map { ($0, $0.rawValue) },
                           width: Theme.menuWidthCompact)
                Button("Start", icon: .record, action: startMeeting)
                    .buttonStyle(StageButtonStyle())
                    .disabled(model.captureGate.owner != nil || service.hasPendingDraftRecovery)
                    .help(service.hasPendingDraftRecovery
                          ? "Recover or discard the interrupted transcript before starting"
                          : "Start local meeting capture")
            }
        }
        .padding(.horizontal, Theme.stagePadding)
        .padding(.vertical, Theme.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .stage {
            // Only the silk follows the level, so nothing else redraws with every audio buffer.
            IsolatedHost {
                MeetingLevel(meeting: service) { level in
                    SilkView(pattern: .meetings, energy: service.isCapturing ? SilkView.energy(level: level) : 0,
                             isWorking: service.isStarting || service.isFinalizing)
                }
            }
        }
        .animation(Theme.snappy, value: service.isCapturing)
    }

    private func stageTitle(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.s1) {
            Text(title)
                .font(.hkStageTitle)
                .tracking(-0.9)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(detail)
                .font(.hkCallout)
                .foregroundStyle(Theme.stageInk2)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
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
        filteredNotes.isEmpty && searchText.isEmpty && !service.isCapturing && !service.isFinalizing
    }

    private var notesList: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            SearchField(prompt: "Search notes", text: $searchText, width: nil,
                        accessibilityLabel: "Search meeting notes")

            if filteredNotes.isEmpty {
                EmptyState(icon: searchText.isEmpty ? .document : .search,
                           title: searchText.isEmpty ? "No notes yet" : "No matches",
                           message: searchText.isEmpty ? "Your meetings land here." : "Try another word.")
            } else {
                ScrollView {
                    LazyVStack(spacing: Theme.s1) {
                        ForEach(filteredNotes) { note in
                            MeetingNoteRow(note: note, isSelected: service.selectedNoteID == note.id) {
                                service.select(note.id)
                            }
                        }
                    }
                    .shadowRoomInside()
                }
                .scrollIndicators(.never)
                .shadowRoomOutside()
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        if service.isCapturing || service.isFinalizing {
            liveTranscript
        } else if let note = selectedNote {
            noteEditor(note)
        } else {
            EmptyState(icon: searchText.isEmpty ? .document : .search,
                       title: searchText.isEmpty ? "Your notes stay here" : "Pick a note",
                       message: searchText.isEmpty ? "Start a meeting. The transcript, summary and action items appear here."
                           : "Select a matching note, or clear the search.")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var liveTranscript: some View {
        VStack(alignment: .leading, spacing: Theme.sectionTitleGap) {
            SectionTitle(service.isFinalizing ? "Saving transcript" : "Live transcript")
            FollowingScroll(text: service.transcriber.text) {
                Text(service.transcriber.text.isEmpty ? "Listening…" : service.transcriber.text)
                    .font(.hkBody)
                    .lineSpacing(Theme.leading)
                    .foregroundStyle(service.transcriber.text.isEmpty ? Theme.ink3 : Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .textSelection(.enabled)
                    .padding(Theme.cardPadding)
            }
            .frame(maxHeight: .infinity)
            .surface(.lifted)
            Text("Audio is never written to disk.")
                .font(.hkCaption)
                .foregroundStyle(Theme.ink3)
        }
    }

    private func noteEditor(_ note: MeetingNote) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.stackGap) {
                HStack(alignment: .firstTextBaseline, spacing: Theme.s2) {
                    VStack(alignment: .leading, spacing: Theme.s1) {
                        TextField("Meeting title", text: binding(for: note, keyPath: \.title))
                            .font(.hkTitle1)
                            .textFieldStyle(.plain)
                        HStack(spacing: Theme.s3) {
                            Text(note.createdAt.formatted(date: .abbreviated, time: .shortened))
                            Text(MeetingDigest.lengthLabel(note.duration))
                            Text("On this Mac")
                        }
                        .font(.hkCallout)
                        .foregroundStyle(Theme.ink2)
                    }
                    Spacer(minLength: Theme.s1)
                    Menu {
                        Button("Export transcript…", systemImage: "doc.text") {
                            beginExport(note.transcript, title: note.title)
                        }
                        Button("Export as Markdown…", systemImage: "doc.richtext") {
                            model.exportMeetingNote(note.id)
                        }
                        Button("Copy as Markdown", systemImage: "doc.on.doc") {
                            model.copyMeetingNote(note.id)
                        }
                        Divider()
                        Button("Delete meeting note…", systemImage: "trash", role: .destructive) {
                            pendingDeleteID = note.id
                        }
                    } label: {
                        Glyph(.more)
                    }
                    .menuStyle(.button)
                    .buttonStyle(IconButtonStyle())
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("More meeting note actions")
                }

                if !model.localTransformService.modelIsAvailable {
                    Label(model.localTransformService.availabilityMessage, icon: .info)
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                }

                noteSection("Summary", text: binding(for: note, keyPath: \.summary), minHeight: Theme.editorShort,
                            empty: "A few lines on what was decided.") {
                    Button("Draft", icon: .sparkle) {
                        Task { await service.generateSummary(for: note.id, with: model.localTransformService) }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(!canGenerate || model.localTransformService.isTransforming)
                }
                noteSection("Action items", text: binding(for: note, keyPath: \.actionItems), minHeight: Theme.editorShort,
                            empty: "Who does what, next.") {
                    Button("Extract", icon: .list) {
                        Task { await service.generateActionItems(for: note.id, with: model.localTransformService) }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(!canGenerate || model.localTransformService.isTransforming)
                }
                noteSection("Transcript", text: binding(for: note, keyPath: \.transcript), minHeight: Theme.editorTall,
                            empty: "") {
                    Text("\(note.transcript.count.formatted()) characters")
                        .font(.hkMeta.monospacedDigit())
                        .foregroundStyle(Theme.ink3)
                }
                if service.isGenerating {
                    ProgressView("Drafting on this Mac…").font(.hkCaption).controlSize(.small)
                }
            }
            .padding(.bottom, Theme.shadowRoom)
            .shadowRoomInside()
        }
        .scrollIndicators(.automatic)
        .shadowRoomOutside()
    }

    private func noteSection<Trailing: View>(_ title: String, text: Binding<String>, minHeight: CGFloat, empty: String,
                                             @ViewBuilder trailing: () -> Trailing) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.s2) {
                Text(title)
                    .font(.hkCallout.weight(.medium))
                    .foregroundStyle(Theme.signal)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Theme.s2)
                trailing()
            }
            .frame(minHeight: Theme.controlHeight)
            .padding(.horizontal, Theme.cardPadding)
            .padding(.top, Theme.s2)
            ZStack(alignment: .topLeading) {
                if text.wrappedValue.isEmpty && !empty.isEmpty {
                    Text(empty)
                        .font(.hkBody)
                        .foregroundStyle(Theme.ink3)
                        .padding(.leading, Theme.textEditorInset)
                        .allowsHitTesting(false)
                }
                TextEditor(text: text)
                    .font(.hkBody)
                    .lineSpacing(Theme.leading)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: minHeight)
                    .disabled(service.isGenerating)
                    .accessibilityLabel("\(title) for meeting note")
                    .accessibilityHint("Edit this section of the selected meeting note.")
            }
            // The editor insets its own text, so it moves out by that much to line up with the title.
            .padding(.horizontal, Theme.cardPadding - Theme.textEditorInset)
            .padding(.top, Theme.s1)
            .padding(.bottom, Theme.s3)
        }
        .surface(.lifted)
    }

    private var canGenerate: Bool {
        selectedNote != nil && !service.isCapturing && !service.isFinalizing && !service.isGenerating &&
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

/// One note in the list: title, first line, and date, lifted when selected, like the sidebar.
private struct MeetingNoteRow: View {
    var note: MeetingNote
    var isSelected: Bool
    var action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Theme.s0) {
                Text(note.title).font(.hkRowTitle).lineLimit(1)
                Text(note.transcript.isEmpty ? "No transcript" : note.transcript)
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
                Text("\(note.createdAt.formatted(date: .abbreviated, time: .shortened)) · \(MeetingDigest.lengthLabel(note.duration))")
                    .font(.hkMeta)
                    .foregroundStyle(Theme.ink3)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.s3)
            .padding(.vertical, Theme.s3)
            .background {
                if isSelected {
                    LiftedShape(radius: Theme.controlRadius, isControl: true)
                } else if hovering {
                    RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(Theme.hover)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Theme.fade, value: hovering)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
