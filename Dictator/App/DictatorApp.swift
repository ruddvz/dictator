import CoreAudio
import SwiftUI

@main
struct DictatorApp: App {
    @NSApplicationDelegateAdaptor(DictatorAppDelegate.self) private var appDelegate

    init() {
        Self.handOffToRunningCopy()
    }

    /// Only one Dictator may run: two would both watch fn and Control, both own the pill, and fight
    /// over the microphone. A second launch (another build, a copy elsewhere on disk) brings the
    /// running one forward and quits.
    private static func handOffToRunningCopy() {
        guard !AppDataDirectory.isRunningTests, let bundleID = Bundle.main.bundleIdentifier else { return }
        let current = NSRunningApplication.current
        guard let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .first(where: { $0.processIdentifier != current.processIdentifier && !$0.isTerminated }) else { return }
        running.activate()
        exit(0)
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .environment(appDelegate.model)
                .frame(minWidth: 980, minHeight: 680)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(Theme.windowSize)
        .windowResizability(.contentMinSize)
        .commands {
            HubCommands(model: appDelegate.model)
            CommandGroup(after: .help) {
                Button("Keyboard Shortcuts") {
                    appDelegate.model.openMainWindow?()
                    appDelegate.model.showsShortcuts = true
                }
                .keyboardShortcut("/")
                Button("Dictator Setup Tour…") { appDelegate.model.openOnboarding() }
            }
        }

        MenuBarExtra {
            DictatorMenu(model: appDelegate.model)
        } label: {
            MenuBarLabel(model: appDelegate.model)
        }
        .menuBarExtraStyle(.menu)
    }
}

/// The menu bar's own commands: Settings on ⌘, from anywhere in the app, a file to transcribe on
/// ⌘O, and the pages on ⌘1 to ⌘7. New Window is gone, as Dictator has one window.
private struct HubCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { show(.settings) }
                .keyboardShortcut(",")
        }
        CommandGroup(replacing: .newItem) {
            Button("Transcribe a File…") {
                show(.files)
                model.wantsFileChooser = true
            }
            .keyboardShortcut("o")
        }
        CommandMenu("Go") {
            ForEach(Array(ContentView.mainScreens.enumerated()), id: \.element) { index, screen in
                Button(screen.sidebarTitle) { show(screen) }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
            }
        }
    }

    private func show(_ screen: AppModel.Screen) {
        model.screen = screen
        model.openMainWindow?()
    }
}

/// Owns the model so dictation, the fn key, the pill and the menu bar work from launch, whether
/// or not the Dictator window is ever opened, like Wispr Flow or TypeWhisper. Closing the window
/// leaves Dictator running in the menu bar.
@MainActor
final class DictatorAppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private let pill = FloatingPillController()
    private let silentHUD = SilentCaptureHUDController()
    private var launchedAtLogin = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        launchedAtLogin = Self.isLoginItemLaunch()
        // A normal launch opens the hub, so start in the Dock; a login launch stays in the menu bar.
        model.isHubWindowOpen = !launchedAtLogin
        model.applyDockVisibility()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !AppDataDirectory.isRunningTests else { return }
        model.start()
        observeHubWindows()
        NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification,
                                               object: nil, queue: .main) { note in
            guard let menu = note.object as? NSMenu else { return }
            MainActor.assumeIsolated { MenuCard.keepVisible(in: menu) }
        }
        pill.attach(to: model)
        silentHUD.attach(to: model)
        model.enableLaunchAtLoginOnFirstRun()
        // Started by the login item: stay in the menu bar, as the window SwiftUI opened isn't wanted.
        if launchedAtLogin {
            DispatchQueue.main.async {
                for window in NSApp.windows where window.isVisible && window.canBecomeMain { window.close() }
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Tracks whether the hub window is open, so the Dock icon can follow it (menu bar first).
    private func observeHubWindows() {
        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didBecomeMainNotification, NSWindow.didDeminiaturizeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard let window = note.object as? NSWindow else { return }
                guard window.sheetParent == nil else { return }
                guard window.canBecomeMain else { return }
                MainActor.assumeIsolated { self?.model.isHubWindowOpen = true }
            }
        }
        // After a close or minimise, look again once AppKit has updated its window list.
        for name in [NSWindow.willCloseNotification, NSWindow.didMiniaturizeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard let closing = note.object as? NSWindow else { return }
                guard closing.sheetParent == nil else { return }
                guard closing.canBecomeMain else { return }
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        self?.model.isHubWindowOpen = NSApp.windows.contains {
                            $0 !== closing && $0.sheetParent == nil && $0.isVisible && !$0.isMiniaturized && $0.canBecomeMain
                        }
                    }
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.prepareForTermination()
        // ggml's Metal backend aborts at exit if a model is still loaded.
        LocalCleanupModel.unloadAllBeforeExit()
    }

    private static func isLoginItemLaunch() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == AEEventID(kAEOpenApplication) else { return false }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }
}

/// The menu bar glyph. It also gives the model a way to open the window that doesn't depend on the
/// window having been opened once, since the label is drawn at launch.
private struct MenuBarLabel: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        // A menu bar item shows one picture and nothing else, so the state is in the picture. The
        // level is read only while listening, and only as one of a few sizes.
        let state = MenuBarState.current(model)
        Image(nsImage: MenuBarIcon.image(state, step: state == .listening ? MenuBarIcon.step(level: model.audio.level) : 0))
        .accessibilityLabel(state == .ready ? "Dictator" : "Dictator, \(state.title())")
        .task {
            model.openMainWindow = {
                model.isHubWindowOpen = true
                // Bring the hub back if it is already open: openWindow on a WindowGroup always
                // makes another window, so Open from the pill used to stack a second hub.
                if let hub = NSApp.windows.first(where: { window in
                    !(window is NSPanel) && window.canBecomeMain && (window.isVisible || window.isMiniaturized)
                }) {
                    if hub.isMiniaturized { hub.deminiaturize(nil) }
                    hub.makeKeyAndOrderFront(nil)
                } else {
                    openWindow(id: "main")
                }
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }
}

private struct DictatorMenu: View {
    @Bindable var model: AppModel

    var body: some View {
        let isTranscribing = model.isFinalizingDictation || model.transcriber.isFinalizing
        let meetingBusy = model.meetingNotes.isStarting || model.meetingNotes.isFinalizing
        let lastText = model.transcriber.text.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. The card: what Dictator is doing, or how to start. A click opens the window.
        card

        Divider()

        // 2. Start / Stop
        Button(model.meetingNotes.isCapturing ? "Stop Meeting and Save" :
               model.meetingNotes.isFinalizing ? "Saving Meeting…" :
               model.meetingNotes.isStarting ? "Cancel Meeting Start" :
               model.isFinalizingSelectedTextEdit ? "Finishing Voice Edit…" :
               model.isSelectedTextEditCapturing ? "Stop Voice Edit" :
               model.isStartingSelectedTextEdit ? "Cancel Voice Edit" :
               isTranscribing ? "Finishing Dictation…" :
               model.audio.isRunning ? "Stop Dictation" : "Start Dictation") {
            if model.meetingNotes.isCapturing || model.meetingNotes.isStarting {
                // stop() also cancels a meeting that is still starting.
                model.meetingNotes.stop()
            } else {
                Task { await model.toggleDictation() }
            }
        }
        .disabled(model.meetingNotes.isFinalizing || isTranscribing)
        if !model.meetingNotes.isCapturing {
            Button("Record Meeting") { model.startMeeting() }
                .disabled(meetingBusy || isTranscribing || model.audio.isRunning)
        }

        Divider()

        if !lastText.isEmpty {
            Section("Last Dictation") {
                Button("Paste Again") {
                    Task { await model.pasteLastDictationAgain() }
                }
                Button("Copy") {
                    model.copyDictationText()
                }
                Button("Correct Last Dictation…") {
                    model.correctLastDictation()
                }
            }
            Divider()
        }

        // 3. Submenus, each with its current choice in the title
        Menu("Microphone: \(microphoneName)") {
            Picker("Microphone", selection: Binding(get: { model.audio.selectedDeviceID },
                                                    set: { model.audio.selectedDeviceID = $0 })) {
                Text("System default").tag(AudioDeviceID?.none)
                ForEach(model.audio.devices) { device in
                    Text(device.name).tag(Optional(device.id))
                }
            }
            .pickerStyle(.inline)
        }
        .disabled(model.audio.isRunning || model.audio.isStarting)

        Menu("Language: \(languageName)") {
            Picker("Language", selection: $model.dictationLanguage) {
                if model.dictationEngine == .whisperKit {
                    Text(DictationLanguage.autoDetect.name).tag(DictationLanguage.autoIdentifier)
                }
                // The same on-device list as Settings, so any saved language shows as selected.
                ForEach(DictationLanguage.onDevice) { language in
                    Text(language.name).tag(language.identifier)
                }
            }
            .pickerStyle(.inline)
            Divider()
            Button("More Languages…") {
                model.openSettings(.dictation)
                model.openMainWindow?()
                NSApp.activate(ignoringOtherApps: true)
            }
        }

        Menu("Engine: \(model.dictationEngine == .parakeet ? "Parakeet" : "Apple Speech")") {
            Picker("Engine", selection: $model.dictationEngine) {
                Text("Apple Speech").tag(DictationEngine.appleSpeech)
                if model.parakeet.isDownloaded {
                    Text("Parakeet (fast)").tag(DictationEngine.parakeet)
                }
                if model.whisperFileTranscriber.selectedModelIsDownloaded {
                    Text("WhisperKit (best accuracy)").tag(DictationEngine.whisperKit)
                }
            }
            .pickerStyle(.inline)
            if !model.parakeet.isDownloaded || !model.whisperFileTranscriber.selectedModelIsDownloaded {
                Divider()
                Button("Download Speech Models…") {
                    model.openSettings(.dictation)
                    model.openMainWindow?()
                    NSApp.activate(ignoringOtherApps: true)
                }
            }
        }

        Divider()

        // 4. History, Transcribe file, Recovery, Last transcription
        Button("Show History") {
            model.screen = .dictation
            model.openMainWindow?()
            NSApp.activate(ignoringOtherApps: true)
        }

        Button("Transcribe a File…") {
            model.screen = .files
            model.wantsFileChooser = true
            model.openMainWindow?()
            NSApp.activate(ignoringOtherApps: true)
        }

        if model.canRecoverLastRecording {
            Button("Recover Last Recording") {
                Task { await model.recoverLastRecording() }
            }
        }

        Divider()

        // 5. Global controls
        Toggle("Pause Shortcuts", isOn: $model.isShortcutsPaused)
        if model.pillHiddenUntil != nil {
            Button("Show Dictation Bar Now") { model.unhideFloatingPill() }
        } else {
            Toggle("Show Dictation Bar", isOn: $model.showsFloatingPill)
        }
        Toggle("Dictation Sounds", isOn: $model.playsDictationSounds)
        Toggle("Mute Audio While Dictating", isOn: $model.mutesAudioWhileDictating)

        Divider()

        // 6. Hub navigation & Quit
        Button("Open Dictator") {
            model.screen = .dictation
            model.openMainWindow?()
            NSApp.activate(ignoringOtherApps: true)
        }

        Button("Settings…") {
            model.screen = .settings
            model.openMainWindow?()
            NSApp.activate(ignoringOtherApps: true)
        }
        .keyboardShortcut(",")

        Divider()

        Button("Quit Dictator") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    @ViewBuilder
    private var card: some View {
        let state = MenuBarState.current(model)
        let today = model.usageLedger.days[UsageLedger.key(for: Date())]?.words ?? 0
        let content = MenuCard.Content(state: state, title: state.title(),
                                       detail: state.detail(instruction: instruction), words: today)
        Button {
            model.screen = state == .meeting || state == .savingMeeting ? .meetings : .dictation
            model.openMainWindow?()
            NSApp.activate(ignoringOtherApps: true)
        } label: {
            if let image = MenuCard.image(content) {
                Image(nsImage: image)
            } else {
                Text("\(content.title) \(content.detail)")
            }
        }
        .accessibilityLabel(content.spoken)
    }

    /// "Hold fn and talk", with whatever the key is.
    private var instruction: String {
        let holds = model.dictationShortcut.usesFunctionKey || model.dictationCaptureBehavior == .hold
        return "\(holds ? "Hold" : "Press") \(model.dictationShortcut.label) and talk"
    }

    private var microphoneName: String {
        guard let id = model.audio.selectedDeviceID else { return "System default" }
        return model.audio.devices.first { $0.id == id }?.name ?? "System default"
    }

    private var languageName: String {
        DictationLanguage.onDevice.first { $0.identifier == model.dictationLanguage }?.name ?? model.dictationLanguage
    }
}
