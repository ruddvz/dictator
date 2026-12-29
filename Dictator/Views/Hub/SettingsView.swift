import CoreAudio
import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Settings: search on the stage, a section list down the left of the sheet, and rows (label,
/// one-line description, control at the right) straight on the paper beside it.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("settingsSection") private var section: Section = .dictation
    @State private var query = ""
    /// The setting a search opened, until it has been seen.
    @State private var found: String?

    /// Short sections, so none scrolls for screens. "General" was split into the first five;
    /// a saved "General" falls back to Dictation.
    enum Section: String, CaseIterable, Identifiable {
        case dictation = "Dictation"
        case shortcuts = "Shortcuts"
        case cleanup = "Cleanup"
        case system = "System"
        case appearance = "Appearance"
        case insertion = "Insertion"
        case data = "Data & privacy"
        case about = "About"
        var id: String { rawValue }

        /// The name shown in the nav. `rawValue` is saved in "settingsSection", so it stays put.
        var title: String { self == .insertion ? "Typing" : rawValue }

        /// Where links to the old General section land.
        static var general: Section { .dictation }

        var icon: HushIcon {
            switch self {
            case .dictation: .mic
            case .shortcuts: .keyboard
            case .cleanup: .sparkle
            case .system: .settings
            case .appearance: .sun
            case .insertion: .cursor
            case .data: .shield
            case .about: .info
            }
        }
    }

    var body: some View {
        HubPage(.settings) {
            StageHeader("Settings", subtitle: "How Dictator listens, writes and looks. Everything stays on this Mac.") {
                SearchField(prompt: "Search settings", text: $query, onClose: query.isEmpty ? nil : { query = "" },
                            isOnStage: true)
                    .onSubmit { if let first = SettingsIndex.matches(query).first { open(first) } }
            }
        } content: {
            // The section list stays put; only the section's content scrolls, so the list is always in reach.
            HStack(alignment: .top, spacing: 0) {
                SettingsNav(section: $section) { query = "" }
                    .frame(width: Theme.settingsNavWidth)
                    .padding(.top, Theme.sheetTop)
                    .padding(.trailing, Theme.splitGap - Theme.pageGutter)
                ScrollViewReader { scroll in ScrollView {
                    VStack(alignment: .leading, spacing: Theme.s6) {
                        if isSearching {
                            SettingsResults(query: query, open: open)
                        } else {
                            switch section {
                            case .dictation: DictationSettings()
                            case .shortcuts: ShortcutSettings()
                            case .cleanup: CleanupSettings()
                            case .system: SystemSettings()
                            case .appearance: AppearanceSettings()
                            case .insertion: InsertionSettings()
                            case .data: DataSettings()
                            case .about: AboutSettings()
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Room inside the scroll view, so hover fills and shadows aren't cut at its sides.
                    .padding(.horizontal, Theme.pageGutter)
                    .padding(.top, Theme.sheetTop - Theme.s1)
                    .padding(.bottom, Theme.s7)
                    .id(isSearching ? "search" : section.rawValue)
                    // The old section leaves almost at once, so two forms never overlap mid-fade;
                    // the new one settles in from just below.
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .offset(y: Theme.reducesMotion ? 0 : Theme.figureGap)),
                        removal: .opacity.animation(.easeOut(duration: Motion.exit))))
                }
                .scrollIndicators(.automatic)
                .environment(\.foundSetting, found)
                .task(id: found) {
                    guard let title = found else { return }
                    // Once the section has taken the results' place.
                    try? await Task.sleep(for: .seconds(Motion.exit + 0.1))
                    guard !Task.isCancelled else { return }
                    withAnimation(Theme.reducesMotion ? nil : Theme.gentle) { scroll.scrollTo(title, anchor: .center) }
                    try? await Task.sleep(for: .seconds(1.8))
                    if !Task.isCancelled { found = nil }
                } }
            }
            .padding(.leading, Theme.pageGutter)
            .frame(maxWidth: Theme.homeWidth + 2 * Theme.pageGutter, alignment: .leading)
            .animation(Theme.snappy, value: section)
            .animation(Theme.snappy, value: isSearching)
        }
    }

    private var isSearching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    private func open(_ entry: SettingsIndex.Entry) {
        section = entry.section
        query = ""
        found = entry.title
    }
}

private struct SettingsNav: View {
    @Binding var section: SettingsView.Section
    /// Also called for the section already open, which is how a search over it ends.
    var onChoose: () -> Void
    @State private var hovered: SettingsView.Section?
    @Namespace private var selection

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s1) {
            ForEach(SettingsView.Section.allCases) { item in
                let selected = item == section
                Button {
                    withAnimation(Theme.snappy) { section = item }
                    onChoose()
                } label: {
                    Text(item.title)
                        .font(.hkNav.weight(selected ? .medium : .regular))
                        .foregroundStyle(selected || hovered == item ? Theme.ink : Theme.ink2)
                        .frame(maxWidth: .infinity, minHeight: Theme.sidebarRow, alignment: .leading)
                        .overlay(alignment: .leading) {
                            if selected {
                                // It hangs in the margin, so the names keep the page's edge.
                                CursorBar(isLit: false)
                                    .matchedGeometryEffect(id: "selection", in: selection)
                                    .offset(x: -Theme.s4)
                            }
                        }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
                .onHover { hovered = $0 ? item : (hovered == item ? nil : hovered) }
            }
        }
        .animation(Theme.fade, value: hovered)
    }
}

// MARK: - Dictation

private struct DictationSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        @Bindable var audio = model.audio

        SettingsGroup(title: "Dictation") {
            SettingsRow(title: "Language", detail: "Recognized on this Mac. Nothing is sent online.") {
                LanguageButton(selection: $model.dictationLanguage,
                               includesAutoDetect: model.dictationEngine == .whisperKit)
            }
            DictationEngineRows()
            SettingsRow(title: "Microphone", detail: microphoneDetail,
                        detailTint: (audio.error ?? model.transcriber.error) == nil ? Theme.ink2 : Theme.danger) {
                MenuPicker(selection: $audio.selectedDeviceID,
                           options: [(AudioDeviceID?.none, "System default")]
                            + audio.devices.map { (Optional($0.id), $0.name) })
                    .disabled(audio.isRunning || audio.isStarting)
                    .help("Stop recording before changing microphones.")
            }
            preferredMicrophonesRow(audio: audio)
        }

        SettingsGroup(title: "While you dictate") {
            SettingsRow(title: "Dictation bar", detail: "The small bar at the bottom of your screen.") {
                RowToggle(isOn: $model.showsFloatingPill, label: "Show the dictation bar")
            }
            SettingsRow(title: "Bar at rest", detail: "Off: nothing sits on screen until you dictate. On: a thin bar stays at the bottom edge.") {
                RowToggle(isOn: $model.showsIdleBar, label: "Show the bar when idle")
            }
            .disabled(!model.showsFloatingPill)
            SettingsRow(title: "Sounds", detail: "A soft cue when the mic opens, when text lands, and when something fails.") {
                RowToggle(isOn: $model.playsDictationSounds, label: "Play dictation sounds")
            }
        }
        .onAppear { model.audio.refreshDevices() }
    }

    private var microphoneDetail: String {
        if let error = model.audio.error ?? model.transcriber.error { return error }
        if let name = model.audio.activeDeviceName { return "Listening with \(name)." }
        return "Used for dictation and meeting notes. Audio is never saved."
    }

    private func preferredMicrophonesRow(audio: AudioService) -> some View {
        let available = audio.devices.filter { device in
            !audio.preferredDeviceNames.contains { $0.localizedCaseInsensitiveCompare(device.name) == .orderedSame }
        }
        return GroupRow {
            HStack(alignment: .center, spacing: Theme.s3) {
                VStack(alignment: .leading, spacing: Theme.s0) {
                    Text("Preferred microphones")
                        .font(.hkRowTitle)
                        .findable("Preferred microphones")
                    Text("Used in order when Microphone is set to System default.")
                        .font(.hkCallout)
                        .foregroundStyle(Theme.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Menu {
                    if available.isEmpty {
                        Text("All connected microphones added")
                    } else {
                        ForEach(available) { device in
                            Button(device.name) {
                                audio.preferredDeviceNames.append(device.name)
                            }
                        }
                    }
                } label: {
                    Label("Add", icon: .plus)
                }
                .menuStyle(.button)
                .buttonStyle(SecondaryButtonStyle())
                .disabled(available.isEmpty || audio.isRunning || audio.isStarting)
                .help(available.isEmpty ? "All connected microphones are already in your priority list." : "Add a connected microphone to your priority list.")
            }

            if !audio.preferredDeviceNames.isEmpty {
                VStack(spacing: Theme.s1) {
                    ForEach(Array(audio.preferredDeviceNames.enumerated()), id: \.offset) { index, name in
                        let isConnected = audio.devices.contains {
                            $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame
                        }
                        HStack(spacing: Theme.s2) {
                            Text("\(index + 1).")
                                .font(.hkMeta.monospacedDigit())
                                .foregroundStyle(Theme.ink3)
                                .frame(minWidth: Theme.s5, alignment: .trailing)
                            Text(name)
                                .font(.hkCallout)
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Text(isConnected ? "Connected" : "Offline")
                                .font(.hkCaption)
                                .foregroundStyle(isConnected ? Theme.signal : Theme.ink3)
                            Spacer(minLength: Theme.s2)
                            Button { movePreferredDevice(audio: audio, from: index, offset: -1) } label: {
                                Label("Move \(name) up", systemImage: "chevron.up")
                            }
                            .buttonStyle(IconButtonStyle())
                            .disabled(index == 0 || audio.isRunning || audio.isStarting)
                            .help("Move up")

                            Button { movePreferredDevice(audio: audio, from: index, offset: 1) } label: {
                                Label("Move \(name) down", systemImage: "chevron.down")
                            }
                            .buttonStyle(IconButtonStyle())
                            .disabled(index >= audio.preferredDeviceNames.count - 1 || audio.isRunning || audio.isStarting)
                            .help("Move down")

                            Button("Remove \(name)", icon: .close) {
                                audio.preferredDeviceNames.remove(at: index)
                            }
                            .buttonStyle(IconButtonStyle())
                            .disabled(audio.isRunning || audio.isStarting)
                            .help("Remove")
                        }
                        .padding(.horizontal, Theme.s3)
                        .padding(.vertical, Theme.s1)
                        .surface(.soft)
                    }
                }
            }
        }
    }

    private func movePreferredDevice(audio: AudioService, from index: Int, offset: Int) {
        let destination = index + offset
        guard audio.preferredDeviceNames.indices.contains(index),
              audio.preferredDeviceNames.indices.contains(destination) else { return }
        audio.preferredDeviceNames.swapAt(index, destination)
    }
}

// MARK: - Shortcuts

private struct ShortcutSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let insertion = model.insertion

        SettingsGroup(title: "Dictation",
                      footer: "Click a shortcut, then press the new keys. fn, a key with ⌘, ⌥ or ⌃, or a side mouse button all work.") {
            SettingsRow(title: "Dictation key",
                        detail: model.dictationShortcutStatus,
                        detailTint: model.dictationShortcutNeedsAttention ? Theme.danger : Theme.ink2) {
                ShortcutRecorder(action: .dictation, combo: model.dictationShortcut.combo,
                                 defaultCombo: DictationShortcut.default.combo, resetLabel: "Reset to fn") {
                    if let combo = $0 { model.dictationShortcut = DictationShortcut(combo) }
                }
            }
            if model.dictationShortcut.usesFunctionKey, model.dictationShortcutNeedsAttention {
                GroupRow {
                    HStack(spacing: Theme.s2) {
                        if AXIsProcessTrusted() {
                            Button("Open Keyboard Settings") {
                                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!)
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        } else {
                            Button("Open Accessibility Settings") {
                                model.openAccessibilitySettings()
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        }
                        Button("Check access") { model.requestFunctionKeyAccessibilityAccess() }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    .task {
                        while !Task.isCancelled && model.dictationShortcutNeedsAttention {
                            model.refreshAccessibilityState()
                            try? await Task.sleep(for: .seconds(1))
                        }
                    }
                }
            }
            if !model.dictationShortcut.usesFunctionKey {
                SettingsRow(title: "Shortcut behavior", detail: "Hold to talk, or press once to start and again to stop.") {
                    MenuPicker(selection: $model.dictationCaptureBehavior,
                               options: DictationCaptureBehavior.allCases.map { ($0, $0.rawValue) })
                }
            }
            SettingsRow(title: "Paste last dictation", detail: model.pasteLastShortcutStatus) {
                ShortcutRecorder(action: .pasteLast, combo: model.pasteLastShortcut?.combo,
                                 defaultCombo: PasteLastShortcut.default.combo, allowsTurningOff: true) {
                    model.pasteLastShortcut = $0.map(PasteLastShortcut.init)
                }
            }
        }

        SettingsGroup(title: "Editing and inserting") {
            SettingsRow(title: "Edit selected text by voice", detail: model.selectedTextEditShortcutStatus) {
                ShortcutRecorder(action: .editSelection, combo: model.selectedTextEditShortcut.combo,
                                 defaultCombo: SelectedTextEditShortcut.default.combo) {
                    if let combo = $0 { model.selectedTextEditShortcut = SelectedTextEditShortcut(combo) }
                }
            }
            SettingsRow(title: "Paste again",
                        detail: insertion.isEnabled ? "Types the last dictation or silent word again, from Home or Silent Use."
                            : "Turn on typing in Settings › Typing to use this.") {
                ShortcutRecorder(action: .insertAgain, combo: insertion.shortcut.combo,
                                 defaultCombo: InsertionShortcut.default.combo) {
                    if let combo = $0 { insertion.shortcut = InsertionShortcut(combo) }
                }
            }
            .disabled(!insertion.isEnabled)
            .opacity(insertion.isEnabled ? 1 : 0.5)
            SettingsRow(title: "Undo the last insertion", detail: "Right after, while the field is unchanged.") {
                KeycapShortcut(label: TextInsertionService.undoShortcut.label, size: 12)
            }
        }

        SettingsGroup(title: "Silent input") {
            SettingsRow(title: "Silent capture", detail: "Hold to capture a word in Train or Silent Use. Holding Control works too.") {
                ShortcutRecorder(action: .silentCapture, combo: model.captureShortcut.combo,
                                 defaultCombo: CaptureShortcut.default.combo) {
                    if let combo = $0 { model.captureShortcut = CaptureShortcut(combo) }
                }
            }
        }
    }
}

// MARK: - Cleanup

private struct CleanupSettings: View {
    @Environment(AppModel.self) private var model

    private var isLocalCleanupFailed: Bool {
        if case .failed = LocalCleanupModel.shared.phase { return true }
        return false
    }

    var body: some View {
        @Bindable var model = model

        SettingsGroup(title: "Cleanup") {
            SettingsRow(title: "Spoken corrections",
                        detail: "Say “scratch that” or “no, actually” to keep the corrected words: “at four, no, actually five” becomes “at five”.") {
                RowToggle(isOn: $model.appliesSpokenCorrections, label: "Apply spoken corrections")
            }
            SettingsRow(title: "Remove filler words", detail: "Drops um, uh, stutters and “you know”. Your words are never reworded.") {
                RowToggle(isOn: $model.cleansDictationFillers, label: "Remove filler words")
            }
            SettingsRow(title: DictationSmartCleanup.hasAppleIntelligence ? "Polish with Apple Intelligence" : "Polish on this Mac",
                        detail: DictationSmartCleanup.isAvailable
                            ? "Catches the fillers rules miss, like “I was like thinking”, and fixes punctuation. On this Mac; it can only remove fillers."
                            : "Needs Apple Intelligence, or the small cleanup model below.") {
                RowToggle(isOn: $model.polishesWithAppleIntelligence, label: "Polish dictation on this Mac")
                    .disabled(!DictationSmartCleanup.isAvailable || !model.cleansDictationFillers)
            }
            if !DictationSmartCleanup.hasAppleIntelligence {
                SettingsRow(title: "Cleanup model",
                            detail: LocalCleanupModel.shared.statusDescription,
                            detailTint: isLocalCleanupFailed ? Theme.danger : Theme.ink2) {
                    LocalCleanupModelControls(isLocked: model.audio.isRunning || model.isFinalizingDictation)
                }
            }
            SettingsRow(title: "Use nearby text for names",
                        detail: model.usesNearbyTextHints
                            ? "Reads a few words around the cursor for names, then forgets them. \(model.insertion.contextAccessStatus)"
                            : "Reads a few words around the cursor to spell names right, then forgets them.") {
                RowToggle(isOn: $model.usesNearbyTextHints, label: "Use nearby text hints")
            }
            if model.usesNearbyTextHints {
                GroupRow {
                    Button("Check access") { model.requestNearbyTextAccess() }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
            SettingsRow(title: "Vocabulary", detail: "Names, terms and phrases Dictator should know.") {
                Button("Open") { model.screen = .personalization }
                    .buttonStyle(SecondaryButtonStyle(minWidth: Theme.buttonMinWidth))
            }
        }

        SettingsGroup(title: "App profiles",
                      footer: "Automatic profiles keep each app’s language, vocabulary, snippets, corrections, writing style, and filler cleanup on this Mac.") {
            DictationAppProfilesEditor()
        }
    }
}

// MARK: - System

private struct SystemSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        SettingsGroup(title: "System", footer: model.launchAtLoginMessage) {
            SettingsRow(title: "Launch at login",
                        detail: "Dictator works from the menu bar with its window closed. Starting at login keeps fn ready.") {
                RowToggle(isOn: Binding(get: { model.launchesAtLogin }, set: { model.setLaunchesAtLogin($0) }),
                          label: "Launch Dictator at login")
            }
            SettingsRow(title: "Always show in Dock",
                        detail: "Off keeps Dictator in the menu bar, with a Dock icon only while this window is open.") {
                RowToggle(isOn: $model.showsInDock, label: "Always show Dictator in the Dock")
            }
            SettingsRow(title: "Mute audio while dictating",
                        detail: "Music and videos go quiet while the mic is open, then come back.") {
                RowToggle(isOn: $model.mutesAudioWhileDictating, label: "Mute audio while dictating")
            }
            if model.mutesAudioWhileDictating {
                SettingsRow(title: "How quiet",
                            detail: "Silence playback completely, or lower volume to 15%.") {
                    MenuPicker(selection: $model.audioDuckingMode,
                               options: AudioDuckingMode.allCases.map { ($0, $0.rawValue) })
                }
            }
        }
    }
}

// MARK: - Appearance

private struct AppearanceSettings: View {
    @Environment(AppModel.self) private var model
    @AppStorage(AppearancePreference.storageKey) private var appearance: AppearancePreference = .light

    var body: some View {
        @Bindable var model = model
        SettingsGroup(title: "Appearance") {
            SettingsRow(title: "Theme", detail: "Fog by day, deep sage at night.") {
                MenuPicker(selection: $appearance,
                           options: AppearancePreference.allCases.map { ($0, $0.rawValue) })
            }
        }
        PageSection("Dictation bar style", subtitle: "How your voice looks while you talk. Point at one to see it move.") {
            HStack(spacing: Theme.controlGap) {
                Text("Black and white")
                    .font(.hkCallout)
                    .foregroundStyle(Theme.ink)
                RowToggle(isOn: $model.pillIsBlackAndWhite, label: "Black and white dictation bar")
            }
        } content: {
            PillStylePicker(selection: $model.pillStyle, blackAndWhite: model.pillIsBlackAndWhite)
        }
    }
}

// MARK: - Insertion

private struct InsertionSettings: View {
    @Environment(AppModel.self) private var model
    @AppStorage("settingsSection") private var section: SettingsView.Section = .insertion

    var body: some View {
        @Bindable var model = model
        @Bindable var insertion = model.insertion
        let enabled = Binding(get: { insertion.isEnabled },
                              set: { value in
                                  if value {
                                      insertion.enable()
                                      if !insertion.isEnabled {
                                          model.requestFunctionKeyAccessibilityAccess()
                                          model.openAccessibilitySettings()
                                      }
                                  } else {
                                      insertion.disable()
                                  }
                              })

        if !insertion.accessibilityAvailable {
            VStack(alignment: .leading, spacing: Theme.s2) {
                HStack(spacing: Theme.s2) {
                    Glyph(.warning, size: Theme.iconM)
                        .foregroundStyle(Theme.danger)
                    Text("Dictator needs Accessibility access")
                        .font(.hkHeadline)
                        .foregroundStyle(Theme.ink)
                }
                Text("macOS asks for this before any app can type where your cursor is.")
                    .font(.hkBody)
                    .foregroundStyle(Theme.ink2)
                Text("Already listed? Turn it off and on again, or remove it with “−” and add this copy with “+”: \(Bundle.main.bundleURL.path)")
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink3)
                    .textSelection(.enabled)
                HStack(spacing: Theme.s2) {
                    Button("Open Accessibility Settings") {
                        model.openAccessibilitySettings()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Button("Check access") {
                        model.requestFunctionKeyAccessibilityAccess()
                        insertion.enable()
                        model.refreshAccessibilityState()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                .padding(.top, Theme.s1)
            }
            .padding(Theme.cardPadding)
            .surface(.outlined)
            .task {
                while !Task.isCancelled && !insertion.accessibilityAvailable {
                    model.refreshAccessibilityState()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }

        SettingsGroup(title: "Typing into other apps",
                      footer: "Password fields are always skipped. Dictator types directly where your cursor is.") {
            SettingsRow(title: "Type where your cursor is", detail: "Dictation goes straight into the text box you’re in.") {
                RowToggle(isOn: enabled, label: "Type into the focused field")
            }
            SettingsRow(title: "Paste fallback", detail: "Some apps, like browsers and VS Code, don’t accept typed text. Dictator pastes there with ⌘V instead.") {
                RowToggle(isOn: $insertion.allowsPasteFallback, label: "Paste fallback")
            }
            .disabled(!insertion.isEnabled)
            .opacity(insertion.isEnabled ? 1 : 0.5)
            SettingsRow(title: "Type as you speak",
                        detail: "Phrases go in as you finish them, in apps like TextEdit and Notes. Elsewhere, and with Parakeet or Code mode, the text arrives at the end.") {
                RowToggle(isOn: $model.typesWhileSpeaking, label: "Type as you speak")
            }
            .disabled(!insertion.isEnabled)
            .opacity(insertion.isEnabled ? 1 : 0.5)
            SettingsRow(title: "Paste again and undo",
                        detail: "\(insertion.shortcut.label) types the last text again; \(TextInsertionService.undoShortcut.label) undoes it while the field is unchanged.") {
                Button("Shortcuts") { section = .shortcuts }
                    .buttonStyle(SecondaryButtonStyle(minWidth: Theme.buttonMinWidth))
            }
        }
    }
}

// MARK: - Data & privacy

private struct DataSettings: View {
    @Environment(AppModel.self) private var model
    @State private var confirmDeleteTemplates = false
    @State private var confirmDeleteSessions = false
    @State private var confirmPersonalBackupImport = false

    var body: some View {
        @Bindable var model = model

        PrivacyPromise()

        SettingsGroup(title: "History") {
            SettingsRow(title: "Keep recent dictations", detail: "Clear them any time from Home.") {
                RowToggle(isOn: $model.savesDictationHistory, label: "Save recent dictations")
            }
            SettingsRow(title: "Delete transcripts after",
                        detail: model.dictationHistoryRetention == .forever
                            ? "Saved transcripts stay until you delete them."
                            : "Older ones are deleted from this Mac, checked whenever Dictator is open.") {
                MenuPicker(selection: $model.dictationHistoryRetention,
                           options: DictationHistoryRetention.allCases.map { ($0, $0.label) })
            }
            .disabled(!model.savesDictationHistory)
            .opacity(model.savesDictationHistory ? 1 : 0.5)
        }

        SettingsGroup(title: "Your files", footer: model.dataMessage) {
            SettingsRow(title: model.datasetArchiveUnreadable ? "Training dataset needs attention" : "Training dataset",
                        detail: model.datasetArchiveUnreadable
                            ? "The saved file couldn’t be read. Its recovery copy is kept in Application Support."
                            : "Silent Lab templates, saved in Application Support.") {
                HStack(spacing: Theme.s2) {
                    Button("Export…") { model.exportDataset() }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(model.datasetArchiveUnreadable)
                    Button("Delete…") { confirmDeleteTemplates = true }
                        .buttonStyle(DestructiveButtonStyle())
                }
            }
            SettingsRow(title: "Session logs",
                        detail: "Motion logs are in Documents. Enable microphone audio in Silent Lab → Setup.") {
                HStack(spacing: Theme.s2) {
                    Button("Export…") { model.exportSessions() }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("Delete…") { confirmDeleteSessions = true }
                        .buttonStyle(DestructiveButtonStyle())
                        .disabled(model.recorder.isRecording)
                }
            }
            SettingsRow(title: "Personal data backup",
                        detail: "Dictations, vocabulary, snippets, corrections and writing styles. No audio.") {
                HStack(spacing: Theme.s2) {
                    Button("Export…") { model.exportPersonalDataBackup() }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("Import…") {
                        confirmPersonalBackupImport = model.selectPersonalDataBackup()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
        .confirmationDialog(model.datasetArchiveUnreadable
                            ? "Remove the unreadable training dataset from this Mac?"
                            : "Delete all training templates from this Mac?",
                            isPresented: $confirmDeleteTemplates, titleVisibility: .visible) {
            Button(model.datasetArchiveUnreadable ? "Remove unreadable dataset" : "Delete templates", role: .destructive) {
                model.clearTrainingData()
            }
        }
        .confirmationDialog("Delete all session logs and local audio files?", isPresented: $confirmDeleteSessions, titleVisibility: .visible) {
            Button("Delete session logs", role: .destructive) { model.deleteSessionLogs() }
        }
        .confirmationDialog("Import personal Dictator backup?", isPresented: $confirmPersonalBackupImport,
                            titleVisibility: .visible) {
            Button("Merge backup") {
                model.applyPersonalDataBackup(using: .merge)
                confirmPersonalBackupImport = model.pendingPersonalDataBackup != nil
            }
            Button("Replace backed-up data", role: .destructive) {
                model.applyPersonalDataBackup(using: .replace)
                confirmPersonalBackupImport = model.pendingPersonalDataBackup != nil
            }
            Button("Cancel", role: .cancel) { model.cancelPersonalDataImport() }
        } message: {
            if let backup = model.pendingPersonalDataBackup {
                if model.dictationHistoryArchiveUnreadable {
                    backupImportMessage(backup.summary, unreadableHistory: true)
                } else {
                    backupImportMessage(backup.summary, unreadableHistory: false)
                }
            } else {
                Text("The selected backup is no longer available.")
            }
        }

    }

    private func backupImportMessage(_ summary: String, unreadableHistory: Bool) -> some View {
        VStack(alignment: .leading, spacing: Theme.s1) {
            Text("Backup: \(summary).")
            Text("Replace overwrites dictations, words, snippets, corrections, writing styles, and app profiles.")
            Text("File transcripts, meeting notes, Silent Lab templates, and session logs stay on this Mac.")
            if unreadableHistory {
                Text("The unreadable dictation archive is replaced. Dictator keeps a recovery copy when possible.")
            }
            Text("Merge keeps local conflicts and adds missing entries. Audio is not included.")
        }
    }
}

/// Dictator's edge over cloud dictation, said once and plainly.
private struct PrivacyPromise: View {
    var body: some View {
        HStack(spacing: Theme.s4) {
            Glyph(.shield)
                .hushIconSize(Theme.iconXL)
                .foregroundStyle(Theme.signal)
                .frame(width: Theme.s7, height: Theme.s7)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.r2, style: .continuous))
            VStack(alignment: .leading, spacing: Theme.s1) {
                Text("Nothing leaves this Mac")
                    .font(.hkTitle3)
                Text("Speech, motion, transcripts and templates are processed and stored locally. No account, no cloud.")
                    .font(.hkCallout)
                    .foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card(padding: Theme.cardPaddingL, style: .soft)
    }
}

// MARK: - About

private struct AboutSettings: View {
    @State private var status: String?

    private let documents: [(title: String, detail: String, name: String, ext: String)] = [
        ("Licenses and attribution", "Open-source code Dictator adapts.", "NOTICE", "md"),
        ("Argmax MIT license", "On-device speech model runtime.", "ARGMAX-MIT-LICENSE", "txt"),
        ("Third-party notices", "Bundled model notices.", "ARGMAX-NOTICES", "txt"),
        ("Local speech models", "Accuracy and speed on this Mac.", "LOCAL_MODEL_EVALUATION", "md"),
    ]

    var body: some View {
        nameplate
        SettingsGroup(title: "Notices", footer: status) {
            ForEach(documents, id: \.name) { item in
                SettingsRow(title: item.title, detail: item.detail) {
                    Button("Open") { open(item.name, item.ext) }
                        .buttonStyle(SecondaryButtonStyle(minWidth: Theme.buttonMinWidth))
                }
            }
        }
    }

    /// The logo on its stage, with the version under it.
    private var nameplate: some View {
        HStack(spacing: Theme.s5) {
            DictatorMark(height: Theme.s8, cursor: Theme.creamHigh, voice: Theme.heroGlow)
            VStack(alignment: .leading, spacing: Theme.s1) {
                Text("Dictator")
                    .font(.hkStageTitle)
                    .tracking(-0.8)
                Text(Wording.tagline)
                    .font(.hkQuote)
                Text(AppVersion.current.line)
                    .font(.hkCallout.monospacedDigit())
                    .foregroundStyle(Theme.stageInk2)
                    .textSelection(.enabled)
            }
            .fixedSize()
            Spacer(minLength: 0)
        }
        .padding(Theme.stagePadding)
        .stage { SilkView(pattern: .home) }
        .accessibilityElement(children: .combine)
    }

    private func open(_ name: String, _ fileExtension: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: fileExtension) else {
            status = "This document is missing from the app bundle."
            return
        }
        status = NSWorkspace.shared.open(url) ? nil : "macOS could not open this document."
    }
}

/// An app a profile can be made for.
private struct PickableApp: Identifiable {
    var name: String
    var bundleIdentifier: String
    var id: String { DictationAppProfile.normalizedBundleIdentifier(bundleIdentifier) }

    /// The apps with a window or Dock icon right now, except Dictator.
    static func running() -> [PickableApp] {
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.processIdentifier != NSRunningApplication.current.processIdentifier }
            .compactMap { app -> PickableApp? in
                guard let name = app.localizedName, let identifier = app.bundleIdentifier,
                      DictationAppProfile.isValidBundleIdentifier(identifier) else { return nil }
                return PickableApp(name: name, bundleIdentifier: identifier)
            }
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// An open panel on the Applications folder; nil when cancelled or the app has no identifier.
    @MainActor static func chooseFromDisk() -> PickableApp? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        panel.message = "Choose the app this profile is for."
        guard panel.runModal() == .OK, let url = panel.url, let bundle = Bundle(url: url),
              let identifier = bundle.bundleIdentifier,
              DictationAppProfile.isValidBundleIdentifier(identifier) else { return nil }
        let name = bundle.infoDictionary?["CFBundleDisplayName"] as? String
            ?? bundle.infoDictionary?["CFBundleName"] as? String
            ?? url.deletingPathExtension().lastPathComponent
        return PickableApp(name: name, bundleIdentifier: identifier)
    }
}

/// An installed app's own icon, or a quiet window glyph when the app isn't on this Mac.
private struct AppIcon: View {
    var bundleIdentifier: String

    var body: some View {
        Group {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().scaledToFit()
            } else {
                Glyph(.window, size: Theme.iconL).foregroundStyle(Theme.ink3)
            }
        }
        .frame(width: Theme.iconXL, height: Theme.iconXL)
        .accessibilityHidden(true)
    }
}

private struct DictationAppProfilesEditor: View {
    private enum CleanupOverride: String, CaseIterable, Identifiable, Hashable {
        case useDefault = "Use default"
        case removeFillers = "Remove fillers"
        case keepFillers = "Keep fillers"

        var id: String { rawValue }
        var value: Bool? {
            switch self {
            case .useDefault: nil
            case .removeFillers: true
            case .keepFillers: false
            }
        }

        init(value: Bool?) {
            switch value {
            case true: self = .removeFillers
            case false: self = .keepFillers
            case nil: self = .useDefault
            }
        }
    }

    @Environment(AppModel.self) private var model
    @State private var appName = ""
    @State private var bundleIdentifier = ""
    @State private var mode: DictationMode = .natural
    @State private var vocabulary = ""
    @State private var languageIdentifier: String?
    @State private var snippets = ""
    @State private var usesAppSnippets = false
    @State private var correctionRules = ""
    @State private var usesAppCorrections = false
    @State private var cleanupOverride = CleanupOverride.useDefault
    @State private var writingStylePresetID: UUID?
    @State private var editingIdentifier: String?
    @State private var showsOverrides = false
    @State private var status = ""
    @State private var statusIsProblem = false
    @State private var deleted: DictationAppProfile?

    private let commonApps: [PickableApp] = [
        .init(name: "Mail", bundleIdentifier: "com.apple.mail"),
        .init(name: "Messages", bundleIdentifier: "com.apple.MobileSMS"),
        .init(name: "Slack", bundleIdentifier: "com.tinyspeck.slackmacgap"),
        .init(name: "Discord", bundleIdentifier: "com.hnc.Discord"),
        .init(name: "Xcode", bundleIdentifier: "com.apple.dt.Xcode"),
        .init(name: "Visual Studio Code", bundleIdentifier: "com.microsoft.VSCode"),
        .init(name: "Safari", bundleIdentifier: "com.apple.Safari"),
        .init(name: "Google Chrome", bundleIdentifier: "com.google.Chrome")
    ]

    var body: some View {
        if let deleted {
            GroupRow {
                UndoBar(message: "\(deleted.appName) profile deleted", hint: "Put this profile back",
                        onUndo: {
                            model.dictationAppProfiles = DictationAppProfile.upserting(deleted, into: model.dictationAppProfiles)
                            self.deleted = nil
                        },
                        onExpire: { self.deleted = nil })
                    .id(deleted.id)
            }
        }
        ForEach(model.dictationAppProfiles) { profile in
            SettingsRow(title: profile.appName, detail: summary(of: profile)) {
                HStack(spacing: Theme.s0) {
                    AppIcon(bundleIdentifier: profile.bundleIdentifier)
                        .padding(.trailing, Theme.s2)
                    Button("Edit", icon: .edit) { load(profile) }
                        .buttonStyle(IconButtonStyle())
                        .help("Edit \(profile.appName) profile")
                    Button("Delete", icon: .trash) {
                        withAnimation(Theme.gentle) {
                            model.deleteDictationAppProfile(bundleIdentifier: profile.bundleIdentifier)
                            deleted = profile
                        }
                        if editingIdentifier == profile.id { resetForm() }
                    }
                    .buttonStyle(IconButtonStyle())
                    .help("Delete \(profile.appName) profile")
                }
            }
        }
        GroupRow {
            HStack(spacing: Theme.s3) {
                if !bundleIdentifier.isEmpty {
                    AppIcon(bundleIdentifier: bundleIdentifier)
                    Text(appName)
                        .font(.hkRowTitle)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .help(bundleIdentifier)
                }
                appMenu
                    .disabled(editingIdentifier != nil)
                Spacer(minLength: 0)
            }
            HStack(spacing: Theme.s2) {
                MenuPicker(selection: $mode,
                           options: DictationMode.allCases.filter { $0 != .automatic }.map { ($0, $0.rawValue) },
                           width: Theme.menuWidthCompact)
                field("Extra names or terms, comma separated", text: $vocabulary)
            }
            DisclosureGroup("Optional app-specific overrides", isExpanded: $showsOverrides) {
                VStack(alignment: .leading, spacing: Theme.stackGap) {
                    HStack(spacing: Theme.controlGap) {
                        Menu {
                            Button("Use default language") { languageIdentifier = nil }
                            if model.dictationEngine == .whisperKit {
                                Button(DictationLanguage.autoDetect.name) { languageIdentifier = DictationLanguage.autoIdentifier }
                            }
                            ForEach(DictationLanguage.onDevice) { language in
                                Button(language.name) { languageIdentifier = language.identifier }
                            }
                        } label: {
                            Label(languageTitle, icon: .globe)
                        }
                        .menuStyle(.button)
                        .buttonStyle(SecondaryButtonStyle())
                        MenuPicker(selection: $cleanupOverride,
                                   options: CleanupOverride.allCases.map { ($0, $0.rawValue) }, width: Theme.menuWidthCompact)
                    }
                    Menu {
                        Button("Use global transform selection") { writingStylePresetID = nil }
                        ForEach(model.writingStylePresets) { preset in
                            Button(preset.name) { writingStylePresetID = preset.id }
                        }
                    } label: {
                        Label(writingStyleTitle, icon: .style)
                    }
                    .menuStyle(.button)
                    .buttonStyle(SecondaryButtonStyle())

                    RowToggle(isOn: $usesAppSnippets, label: "Use app-specific spoken snippets")
                    if usesAppSnippets {
                        TextEditor(text: $snippets)
                            .font(.hkBody.monospaced())
                            .frame(minHeight: Theme.editorShort, maxHeight: Theme.editorShortMax)
                            .editorField()
                            .accessibilityLabel("App-specific spoken snippets")
                            .accessibilityHint("Enter one spoken cue and expansion per line.")
                        Text("One per line: spoken cue => expanded phrase. An empty list disables global snippets for this app.")
                            .font(.hkCaption)
                            .foregroundStyle(Theme.ink2)
                    }

                    RowToggle(isOn: $usesAppCorrections, label: "Use app-specific correction rules")
                    if usesAppCorrections {
                        TextEditor(text: $correctionRules)
                            .font(.hkBody.monospaced())
                            .frame(minHeight: Theme.editorShort, maxHeight: Theme.editorShortMax)
                            .editorField()
                            .accessibilityLabel("App-specific correction rules")
                            .accessibilityHint("Enter one recognized phrase and its correction per line.")
                        Text("One per line: recognized phrase => corrected phrase. The global correction switch remains the master control.")
                            .font(.hkCaption)
                            .foregroundStyle(Theme.ink2)
                    }
                    Text("These settings apply only when Dictation mode is Automatic. Default language uses your global choice; default cleanup follows Settings.")
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                }
                .padding(.top, Theme.s2)
            }
            .font(.hkCallout)
            .tint(Theme.ink2)
            HStack(spacing: Theme.s2) {
                Button(editingIdentifier == nil ? "Add profile" : "Save profile") { save() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(appName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              appName.count > 80 || vocabulary.utf8.count > DictationAppProfile.maximumCustomizationBytes ||
                              (editingIdentifier == nil && model.dictationAppProfiles.count >= DictatorPersonalDataBackup.maximumAppProfiles) ||
                              !DictationAppProfile.isValidBundleIdentifier(bundleIdentifier))
                if editingIdentifier != nil {
                    Button("Cancel") { resetForm() }
                        .buttonStyle(SecondaryButtonStyle())
                }
                if !status.isEmpty {
                    Text(status)
                        .font(.hkCaption)
                        .foregroundStyle(statusIsProblem ? Theme.danger : Theme.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// Pick the app instead of typing its bundle identifier: what's open now, other apps people
    /// often want a profile for, or any app on disk.
    private var appMenu: some View {
        Menu {
            let running = PickableApp.running()
            Section("Open now") {
                ForEach(running) { app in Button(app.name) { choose(app) } }
            }
            let others = commonApps.filter { app in
                !running.contains { $0.id == app.id }
                    && NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleIdentifier) != nil
            }
            if !others.isEmpty {
                Section("Also on this Mac") {
                    ForEach(others) { app in Button(app.name) { choose(app) } }
                }
            }
            Divider()
            Button("Choose another app…") {
                if let app = PickableApp.chooseFromDisk() { choose(app) }
            }
        } label: {
            Label(bundleIdentifier.isEmpty ? "Choose an app" : "Change", icon: .grid)
                .labelStyle(.titleAndIcon)
        }
        .menuStyle(.button)
        .buttonStyle(SecondaryButtonStyle())
        .fixedSize()
        .accessibilityLabel(bundleIdentifier.isEmpty ? "Choose an app" : "Change app, now \(appName)")
    }

    /// Picking an app that already has a profile opens that profile, so saving can't replace it unseen.
    private func choose(_ app: PickableApp) {
        if editingIdentifier == nil,
           let existing = DictationAppProfile.profile(for: app.bundleIdentifier, in: model.dictationAppProfiles) {
            load(existing)
            return
        }
        appName = String(app.name.prefix(80))
        bundleIdentifier = app.bundleIdentifier
        status = ""
    }

    /// "Email · 3 extra words · own snippets": what the profile changes, in plain words.
    private func summary(of profile: DictationAppProfile) -> String {
        var parts = [profile.mode.rawValue]
        if let identifier = profile.languageIdentifier {
            parts.append(DictationLanguage.onDevice.first { $0.identifier == identifier }?.name ?? identifier)
        }
        let words = DictationVocabulary.terms(from: profile.vocabulary).count
        if words > 0 { parts.append("\(words) extra word\(words == 1 ? "" : "s")") }
        if profile.snippets != nil { parts.append("own snippets") }
        if profile.correctionRules != nil { parts.append("own corrections") }
        if let cleans = profile.cleansFillers { parts.append(cleans ? "removes fillers" : "keeps fillers") }
        return parts.joined(separator: " · ")
    }

    private func field(_ prompt: String, text: Binding<String>) -> some View {
        TextField(prompt, text: text)
            .textFieldStyle(.plain)
            .font(.hkBody)
            .padding(.horizontal, Theme.s3)
            .frame(height: Theme.controlHeight)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: Theme.hairlineWidth))
    }

    private func load(_ profile: DictationAppProfile) {
        appName = profile.appName
        bundleIdentifier = profile.bundleIdentifier
        mode = profile.mode
        vocabulary = profile.vocabulary
        languageIdentifier = profile.languageIdentifier
        snippets = profile.snippets ?? ""
        usesAppSnippets = profile.snippets != nil
        correctionRules = profile.correctionRules ?? ""
        usesAppCorrections = profile.correctionRules != nil
        cleanupOverride = CleanupOverride(value: profile.cleansFillers)
        writingStylePresetID = profile.writingStylePresetID
        editingIdentifier = profile.id
        showsOverrides = profile.languageIdentifier != nil || profile.snippets != nil ||
            profile.correctionRules != nil || profile.cleansFillers != nil || profile.writingStylePresetID != nil
        status = "Editing \(profile.appName)."
        statusIsProblem = false
    }

    private func save() {
        guard model.saveDictationAppProfile(appName: appName, bundleIdentifier: bundleIdentifier,
                                            mode: mode, vocabulary: vocabulary,
                                            languageIdentifier: languageIdentifier,
                                            snippets: usesAppSnippets ? snippets : nil,
                                            correctionRules: usesAppCorrections ? correctionRules : nil,
                                            cleansFillers: cleanupOverride.value,
                                            writingStylePresetID: writingStylePresetID) else {
            status = "Couldn’t save. Check the snippets and corrections, and that the language is still available on this Mac."
            statusIsProblem = true
            return
        }
        if let editingIdentifier,
           DictationAppProfile.normalizedBundleIdentifier(editingIdentifier) !=
            DictationAppProfile.normalizedBundleIdentifier(bundleIdentifier) {
            model.deleteDictationAppProfile(bundleIdentifier: editingIdentifier)
        }
        resetForm(message: "Saved on this Mac.")
    }

    private func resetForm(message: String = "") {
        appName = ""
        bundleIdentifier = ""
        mode = .natural
        vocabulary = ""
        languageIdentifier = nil
        snippets = ""
        usesAppSnippets = false
        correctionRules = ""
        usesAppCorrections = false
        cleanupOverride = .useDefault
        writingStylePresetID = nil
        editingIdentifier = nil
        status = message
        statusIsProblem = false
    }

    private var languageTitle: String {
        guard let languageIdentifier else { return "Use default language" }
        return DictationLanguage.named(languageIdentifier).name
    }

    private var writingStyleTitle: String {
        guard let writingStylePresetID else { return "Use global transform selection" }
        return model.writingStylePresets.first { $0.id == writingStylePresetID }?.name ?? "Choose a writing style"
    }
}

