import AppKit
import SwiftUI

private struct WritingStyleEditorRequest: Identifiable {
    var id = UUID()
    var preset: WritingStylePreset?
}

struct TransformView: View {
    @Environment(AppModel.self) private var model
    @State private var selectedAction: LocalWritingTransform = .polish
    @State private var selectedStyleID: UUID?
    @State private var selectedStyleCameFromProfile = false
    @State private var lastSynchronizedDictationGeneration: Int?
    @State private var previewAction: LocalWritingTransform?
    @State private var previewLabel: String?
    @State private var draft = ""
    @Environment(\.pictureRewrite) private var pictureRewrite
    @State private var sourceSnapshot = ""
    @State private var errorTitle = "Couldn’t create a preview"
    @State private var errorMessage: String?
    @State private var statusMessage: String?
    @State private var styleEditorRequest: WritingStyleEditorRequest?
    @State private var stylePendingDeletion: WritingStylePreset?

    private var currentText: String { model.transcriber.text }
    private var isBusy: Bool { model.audio.isRunning || model.isFinalizingDictation || model.transcriber.isFinalizing }
    private var selectedStyle: WritingStylePreset? {
        model.writingStylePresets.first { $0.id == selectedStyleID }
    }
    private var normalizedSourceSnapshot: String {
        sourceSnapshot.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private var normalizedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private var canGenerate: Bool {
        let requiresLanguageModel = selectedStyle != nil || selectedAction.requiresLanguageModel
        return !currentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !isBusy &&
            !model.localTransformService.isTransforming &&
            (!requiresLanguageModel || model.localTransformService.modelIsAvailable)
    }
    private var canApplyPreview: Bool {
        !normalizedDraft.isEmpty &&
            !sourceSnapshot.isEmpty && currentText == sourceSnapshot &&
            normalizedDraft != normalizedSourceSnapshot && !isBusy
    }

    var body: some View {
        HubPage(.transforms, fillsWidth: true) {
            StageHeader("Transforms", subtitle: "You said it. Now say it better. Nothing changes until you say so.") {
                Button("New transform", icon: .plus) {
                    styleEditorRequest = WritingStyleEditorRequest(preset: nil)
                }
                .buttonStyle(StageButtonStyle())
                .disabled(model.writingStylePresets.count >= WritingStylePreset.maximumCount || model.localTransformService.isTransforming)
                .help(model.writingStylePresets.count >= WritingStylePreset.maximumCount
                      ? "You have all \(WritingStylePreset.maximumCount) of your own transforms. Delete one to add another."
                      : "Write your own instruction")
            }
        } content: {
            HStack(spacing: 0) {
                rail.frame(width: Theme.railWidth)
                ColumnRule()
                SheetScroll {
                    source
                    if !draft.isEmpty { result }
                    if model.canUndoLocalTransform { undoRow }
                    selectedTextEditCard
                        .padding(.top, Theme.s5)
                        .overlay(alignment: .top) { RowDivider() }
                    if !model.localTransformService.modelIsAvailable {
                        Label(model.localTransformService.availabilityMessage, icon: .info)
                            .font(.hkCaption)
                            .foregroundStyle(Theme.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .alert(errorTitle, isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "Please try again.")
        }
        .sheet(item: $styleEditorRequest) { request in
            WritingStylePresetEditor(preset: request.preset) { name, instructions in
                saveStyle(name: name, instructions: instructions, editing: request.preset)
            }
        }
        .confirmationDialog("Delete this transform?", isPresented: Binding(
            get: { stylePendingDeletion != nil }, set: { if !$0 { stylePendingDeletion = nil } }),
            titleVisibility: .visible) {
            Button("Delete transform", role: .destructive) {
                if let stylePendingDeletion { deleteStyle(stylePendingDeletion) }
                stylePendingDeletion = nil
            }
            Button("Cancel", role: .cancel) { stylePendingDeletion = nil }
        } message: {
            Text("This removes the transform from this Mac. It does not change any transcripts.")
        }
        .onChange(of: currentText) { oldText, newText in
            guard oldText != newText else { return }
            invalidatePreviewForTranscriptChange()
        }
        .onAppear {
            syncAutomaticProfileStyle()
            if let pictureRewrite {
                sourceSnapshot = currentText
                previewAction = selectedAction
                draft = pictureRewrite
            }
        }
        .onChange(of: model.dictationResultGeneration) { _, _ in syncAutomaticProfileStyle() }
    }

    private var selectedTextEditCard: some View {
        SettingsGroup(title: "Or do it anywhere, by voice") {
            if model.selectedTextEditOriginal.isEmpty {
                SettingsRow(title: "Select text anywhere, hold the shortcut, say the change",
                            detail: model.insertion.isEnabled ? model.selectedTextEditShortcutStatus
                                : "Needs “Type where your cursor is” in Settings › Typing.") {
                    if model.insertion.isEnabled {
                        KeycapShortcut(label: model.selectedTextEditShortcut.label, size: 13)
                    } else {
                        Button("Turn on") {
                            UserDefaults.standard.set(SettingsView.Section.insertion.rawValue, forKey: "settingsSection")
                            model.screen = .settings
                        }
                        .buttonStyle(SecondaryButtonStyle(minWidth: Theme.buttonMinWidth))
                    }
                }
            } else {
            GroupRow {
            VStack(alignment: .leading, spacing: Theme.stackGap) {
                Group {
                    HStack {
                        Label("Selection from \(model.selectedTextEditTargetName ?? "another app")", icon: .cursor)
                            .font(.hkCallout.weight(.semibold))
                        Spacer()
                        Button(model.selectedTextEditApplied ? "Done" : "Discard", icon: .close) {
                            model.clearSelectedTextEdit()
                        }
                            .buttonStyle(SecondaryButtonStyle())
                            .disabled(model.isSelectedTextEditCapturing || model.isFinalizingSelectedTextEdit || model.isApplyingSelectedTextEdit)
                    }

                    VStack(alignment: .leading, spacing: Theme.s1) {
                        Text("Original selection").font(.hkCaption.weight(.semibold)).foregroundStyle(Theme.ink2)
                        Text(model.selectedTextEditOriginal)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(Theme.s3)
                            .surface(.outlined, radius: Theme.controlRadius)
                    }

                    VStack(alignment: .leading, spacing: Theme.s1) {
                        Text(model.isSelectedTextEditCapturing ? "Live edit instruction" : "Edit instruction")
                            .font(.hkCaption.weight(.semibold)).foregroundStyle(Theme.ink2)
                        if model.isSelectedTextEditCapturing {
                            Text(model.selectedTextEditLiveInstruction.isEmpty
                                 ? "Listening…"
                                 : model.selectedTextEditLiveInstruction)
                                .frame(maxWidth: .infinity, minHeight: Theme.editorShort, alignment: .topLeading)
                                .padding(Theme.s3)
                                .surface(.outlined, radius: Theme.controlRadius)
                        } else {
                            TextEditor(text: Binding(
                                get: { model.selectedTextEditInstruction },
                                set: { model.updateSelectedTextEditInstruction($0) }))
                                .font(.hkBody)
                                .frame(minHeight: Theme.editorShort, maxHeight: Theme.editorShortMax)
                                .disabled(model.isFinalizingSelectedTextEdit || model.isGeneratingSelectedTextEdit || model.isApplyingSelectedTextEdit)
                                .editorField()
                                .accessibilityLabel("Selected-text editing instruction")
                                .accessibilityHint("Describe how Dictator should rewrite the selected text.")
                        }
                    }

                    HStack(spacing: Theme.controlGap) {
                        Button {
                            Task { await model.previewSelectedTextEdit() }
                        } label: {
                            Label(model.isGeneratingSelectedTextEdit ? "Creating preview…" : "Preview edit",
                                  icon: model.isGeneratingSelectedTextEdit ? .clock : .sparkle)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!model.canPreviewSelectedTextEdit)

                        if !model.selectedTextEditDraft.isEmpty {
                            if model.selectedTextEditApplied {
                                Label("Applied once. Undo with \(TextInsertionService.undoShortcut.label) in that field.", icon: .checkCircle)
                                    .font(.hkCaption)
                                    .foregroundStyle(Theme.ink2)
                            } else {
                                Button("Apply to \(model.selectedTextEditTargetName ?? "original app")",
                                       icon: .insert) {
                                    Task { await model.applySelectedTextEdit() }
                                }
                                .buttonStyle(SecondaryButtonStyle())
                                .disabled(!model.canApplySelectedTextEdit)
                            }
                        }
                    }

                    if !model.selectedTextEditDraft.isEmpty {
                        VStack(alignment: .leading, spacing: Theme.s1) {
                            Text("Preview, review before applying").font(.hkCaption.weight(.semibold)).foregroundStyle(Theme.ink2)
                            TextEditor(text: Binding(
                                get: { model.selectedTextEditDraft },
                                set: { model.updateSelectedTextEditDraft($0) }))
                                .font(.hkBody)
                                .frame(minHeight: Theme.editorShort, maxHeight: Theme.editorTall)
                                .disabled(model.isApplyingSelectedTextEdit || model.selectedTextEditApplied)
                                .editorField()
                                .accessibilityLabel("Selected-text rewrite preview")
                                .accessibilityHint("Review or edit the result before applying it.")
                        }
                    }

                    if let status = model.selectedTextEditStatus {
                        Label(status, icon: model.selectedTextEditApplied ? .checkCircle : .info)
                            .font(.hkCaption)
                            .foregroundStyle(Theme.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if !model.localTransformService.modelIsAvailable {
                    Text(model.localTransformService.availabilityMessage)
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            }
            }
        }
    }

    // MARK: You said

    /// The text to work on, and the one action: the chosen transform, by name.
    @ViewBuilder
    private var source: some View {
        if currentText.isEmpty { nothingSaid } else { editor }
    }

    private var nothingSaid: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            Text("Say something first.").font(.hkTitle1).tracking(-0.6)
            Text("Transforms work on your latest dictation. Dictate something new, or bring one back from History.")
                .font(.hkCallout)
                .foregroundStyle(Theme.ink2)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Theme.controlGap) {
                if let latest = model.dictationHistory.first {
                    Button("Use my last dictation", icon: .undo) { model.restoreDictation(latest) }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(isBusy)
                        .help(latest.text)
                }
                Button("Go to Home") { withAnimation(Theme.snappy) { model.screen = .dictation } }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, Theme.s1)
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            HStack {
                Text("You said")
                    .font(.hkCaption.weight(.medium))
                    .foregroundStyle(Theme.signal)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Theme.s2)
                if !currentText.isEmpty {
                    Text(currentText.count == 1 ? "1 character" : "\(currentText.count.formatted()) characters")
                        .font(.hkMeta.monospacedDigit())
                        .foregroundStyle(Theme.ink3)
                }
            }
            GrowingEditor(text: transcriptBinding, font: .hkReading, lineSpacing: Theme.readingLeading,
                          minHeight: Theme.editorShort,
                          label: "Text to transform", hint: "Enter or edit the text you want Dictator to transform.")
                .disabled(isBusy)
            HStack(spacing: Theme.s3) {
                Button {
                    Task { await createPreview() }
                } label: {
                    Label(model.localTransformService.isTransforming ? "Working…" : selectedName,
                          icon: model.localTransformService.isTransforming ? .clock : .sparkle)
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!canGenerate)
                .help("Show the result, without changing your text (⌘↩)")
                Text(statusMessage ?? runsWhere)
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink3)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var selectedName: String { selectedStyle?.name ?? selectedAction.rawValue }

    private var runsWhere: String {
        if selectedStyle == nil && !selectedAction.requiresLanguageModel { return "Text rules, instant" }
        return model.localTransformService.modelIsAvailable ? "Runs on this Mac" : "Needs the on-device model"
    }

    private var transcriptBinding: Binding<String> {
        Binding(get: { model.transcriber.text }, set: { model.editCurrentDictation($0) })
    }

    /// One line in the rail: a built-in transform or one of yours.
    private enum TransformChoice: Identifiable {
        case builtIn(LocalWritingTransform)
        case custom(WritingStylePreset)

        var id: String {
            switch self {
            case .builtIn(let action): "builtin-\(action.rawValue)"
            case .custom(let style): style.id.uuidString
            }
        }
    }

    private var transformChoices: [TransformChoice] {
        LocalWritingTransform.allCases.map(TransformChoice.builtIn) + model.writingStylePresets.map(TransformChoice.custom)
    }

    // MARK: Rail

    /// Built-in transforms, then your own. "New transform" on the stage adds one.
    private var rail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s0) {
                ForEach(transformChoices) { choice in
                    if case .custom(let style) = choice, style.id == model.writingStylePresets.first?.id {
                        Text("Yours, \(model.writingStylePresets.count) of \(WritingStylePreset.maximumCount)")
                            .font(.hkCaption.weight(.medium).monospacedDigit())
                            .foregroundStyle(Theme.ink3)
                            .padding(.horizontal, Theme.s3)
                            .padding(.top, Theme.s4)
                            .padding(.bottom, Theme.s1)
                    }
                    railRow(choice)
                }
            }
            .padding(.leading, Theme.pageGutter - Theme.s3)
            .padding(.trailing, Theme.s4)
            .padding(.top, Theme.s5)
            .padding(.bottom, Theme.s5)
        }
        .scrollIndicators(.never)
    }

    @ViewBuilder
    private func railRow(_ choice: TransformChoice) -> some View {
        switch choice {
        case .builtIn(let action):
            let selected = selectedStyle == nil && selectedAction == action
            RailRow(isSelected: selected) {
                selectedAction = action
                selectedStyleID = nil
                selectedStyleCameFromProfile = false
                clearPreview()
            } content: { hovering in
                railLabel(action.rawValue, detail: action.summary, symbol: action.symbol, selected: selected, hovering: hovering)
            }
            .help(action.requiresLanguageModel && !model.localTransformService.modelIsAvailable
                  ? action.description + " Needs the on-device model." : action.description)
            .disabled(model.localTransformService.isTransforming)
        case .custom(let style):
            let selected = selectedStyleID == style.id
            RailRow(isSelected: selected) {
                selectedStyleID = style.id
                selectedStyleCameFromProfile = false
                clearPreview()
            } content: { hovering in
                railLabel(style.name, detail: style.instructions, symbol: "textformat", selected: selected, hovering: hovering)
                    // Room for the ⋯ button, which sits over the row because a button can't hold a menu.
                    .padding(.trailing, Theme.s5)
            }
            .disabled(model.localTransformService.isTransforming)
            .contextMenu { customActions(style) }
            .accessibilityAction(named: "Edit transform") {
                styleEditorRequest = WritingStyleEditorRequest(preset: style)
            }
            .accessibilityAction(named: "Delete transform") {
                stylePendingDeletion = style
            }
            .help(style.instructions)
            .overlay(alignment: .trailing) {
                Menu { customActions(style) } label: { Glyph(.more) }
                    .menuStyle(.button)
                    .buttonStyle(IconButtonStyle())
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .padding(.trailing, Theme.s1)
                    .help("Edit or delete “\(style.name)”")
                    .accessibilityLabel("Actions for \(style.name)")
            }
        }
    }

    private func railLabel(_ title: String, detail: String, symbol: String, selected: Bool, hovering: Bool) -> some View {
        HStack(alignment: .center, spacing: Theme.s3) {
            SymbolGlyph(symbol, size: Theme.iconL)
                .hushIconActive(selected)
                .hushIconHover(hovering)
                .foregroundStyle(selected ? Theme.signal : Theme.ink3)
                .frame(width: Theme.iconColumn)
            VStack(alignment: .leading, spacing: Theme.s0) {
                Text(title)
                    .font(.hkCallout.weight(selected ? .medium : .regular))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(.hkCaption)
                    .foregroundStyle(selected ? Theme.ink2 : Theme.ink3)
            }
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    /// Edit and Delete for one of your own transforms: the row's ⋯ button and its right-click menu.
    @ViewBuilder
    private func customActions(_ style: WritingStylePreset) -> some View {
        Button("Edit transform…", systemImage: "pencil") {
            styleEditorRequest = WritingStyleEditorRequest(preset: style)
        }
        Button("Delete transform…", systemImage: "trash", role: .destructive) {
            stylePendingDeletion = style
        }
    }

    // MARK: Dictator says

    private var result: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            HStack {
                Text("Dictator says")
                    .font(.hkCaption.weight(.medium))
                    .foregroundStyle(Theme.signal)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Theme.s2)
                Text(previewLabel ?? (previewAction ?? selectedAction).rawValue)
                    .font(.hkMeta)
                    .foregroundStyle(Theme.ink3)
            }
            // Large while it is a line or two, then a size for reading.
            GrowingEditor(text: $draft, font: draft.count < 180 ? .hkTitle1 : .hkReading,
                          lineSpacing: Theme.readingLeading, minHeight: Theme.editorShort,
                          label: "Transform preview", hint: "Review or edit the transformed text before copying it.")
            HStack(spacing: Theme.s2) {
                Button("Use this version", icon: .check) {
                    guard model.applyLocalTransform(draft, basedOn: sourceSnapshot) else {
                        statusMessage = currentText == sourceSnapshot
                            ? "Your text could not be updated. Try again."
                            : "Your text changed. Run the transform again first."
                        return
                    }
                    sourceSnapshot = ""
                    draft = ""
                    previewAction = nil
                    previewLabel = nil
                    statusMessage = "Applied. You can undo it."
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!canApplyPreview)
                CopyButton {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(draft, forType: .string)
                    statusMessage = "Preview copied."
                }
                if sourceSnapshot != currentText {
                    Label("Your text changed. Run it again.", icon: .warning)
                        .font(.hkCaption)
                        .foregroundStyle(Theme.finishing)
                } else if normalizedDraft == normalizedSourceSnapshot {
                    Label("Same as your text.", icon: .checkCircle)
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                }
            }
        }
        .padding(.top, Theme.s5)
        .overlay(alignment: .top) { RowDivider() }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private var undoRow: some View {
        SettingsRow(title: "Undo the last transform", detail: "Puts your previous text back.") {
            Button("Undo", icon: .undo) {
                model.undoLocalTransform()
                draft = ""
                sourceSnapshot = ""
                previewAction = nil
                previewLabel = nil
                statusMessage = "Your previous text is back."
            }
            .buttonStyle(SecondaryButtonStyle())
        }
    }

    private func invalidatePreviewForTranscriptChange() {
        guard !sourceSnapshot.isEmpty || !draft.isEmpty else { return }
        draft = ""
        sourceSnapshot = ""
        previewAction = nil
        previewLabel = nil
        statusMessage = "Your text changed. Run the transform again."
    }

    @MainActor
    private func createPreview() async {
        let source = currentText
        let action = selectedAction
        let style = selectedStyle
        sourceSnapshot = source
        errorTitle = "Couldn’t create a preview"
        errorMessage = nil
        statusMessage = nil
        do {
            let result: String
            if let style {
                result = try await model.localTransformService.transform(source, using: style)
            } else {
                result = try await model.localTransformService.transform(source, using: action)
            }
            guard selectedAction == action, selectedStyle == style, currentText == source else { return }
            previewAction = style == nil ? action : nil
            previewLabel = style?.name ?? action.rawValue
            withAnimation(Theme.gentle) { draft = result }
        } catch {
            sourceSnapshot = ""
            errorMessage = error.localizedDescription
        }
    }

    private func clearPreview() {
        previewAction = nil
        previewLabel = nil
        draft = ""
        sourceSnapshot = ""
        statusMessage = nil
    }

    private func syncAutomaticProfileStyle() {
        let generation = model.dictationResultGeneration
        guard lastSynchronizedDictationGeneration != generation else { return }
        lastSynchronizedDictationGeneration = generation
        if model.activeDictationProfileName != nil, let requestedID = model.activeDictationWritingStylePresetID,
           model.writingStylePresets.contains(where: { $0.id == requestedID }) {
            selectedStyleID = requestedID
            selectedStyleCameFromProfile = true
        } else if selectedStyleCameFromProfile {
            selectedStyleID = nil
            selectedStyleCameFromProfile = false
        }
        clearPreview()
    }

    private func saveStyle(name: String, instructions: String, editing: WritingStylePreset?) -> String? {
        if let issue = WritingStylePreset.validationIssue(name: name, instructions: instructions) { return issue }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.writingStylePresets.contains(where: {
            $0.id != editing?.id && $0.name.compare(cleanName, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }) else { return "A transform with that name already exists." }
        guard editing != nil || model.writingStylePresets.count < WritingStylePreset.maximumCount else {
            return "You can save up to \(WritingStylePreset.maximumCount) custom transforms."
        }

        var updated = model.writingStylePresets
        let preset = WritingStylePreset(id: editing?.id ?? UUID(), name: cleanName,
                                        instructions: instructions.trimmingCharacters(in: .whitespacesAndNewlines))
        if let index = updated.firstIndex(where: { $0.id == preset.id }) { updated[index] = preset }
        else { updated.append(preset) }
        do {
            try model.saveWritingStylePresets(updated)
            selectedStyleID = preset.id
            selectedStyleCameFromProfile = false
            clearPreview()
            return nil
        } catch {
            return "Couldn’t save this transform: \(error.localizedDescription)"
        }
    }

    private func deleteStyle(_ style: WritingStylePreset) {
        let updated = model.writingStylePresets.filter { $0.id != style.id }
        do {
            try model.saveWritingStylePresets(updated)
            model.clearAppProfileStyleReference(style.id)
            if selectedStyleID == style.id {
                selectedStyleID = nil
                selectedStyleCameFromProfile = false
            }
            clearPreview()
        } catch {
            errorTitle = "Couldn’t delete transform"
            errorMessage = "Couldn’t delete this transform: \(error.localizedDescription)"
        }
    }
}

private struct WritingStylePresetEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var instructions: String
    @State private var validationMessage: String?
    private let isNew: Bool
    let onSave: (String, String) -> String?

    init(preset: WritingStylePreset?, onSave: @escaping (String, String) -> String?) {
        isNew = preset == nil
        _name = State(initialValue: preset?.name ?? "")
        _instructions = State(initialValue: preset?.instructions ?? "")
        self.onSave = onSave
    }

    var body: some View {
        EditorSheet(title: isNew ? "New transform" : "Edit transform",
                    subtitle: "Rewrites text on this Mac with your instruction.",
                    primaryTitle: isNew ? "Create" : "Save", canSave: canSave, onSave: save) {
            SheetField(label: "Name", prompt: "For example: Warm and concise", text: $name,
                       hint: "\(name.count) / 32 characters", autofocus: isNew)
            SheetField(label: "Instruction",
                       prompt: "Describe the tone or format",
                       text: $instructions,
                       hint: "\(instructions.count) / 500 characters · For example: Translate into French and keep product names unchanged.",
                       multiline: true)
            if let validationMessage {
                SheetNotice(message: validationMessage)
            }
        }
        .animation(Theme.snappy, value: validationMessage)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func save() {
        validationMessage = onSave(name, instructions)
        if validationMessage == nil { dismiss() }
    }
}
