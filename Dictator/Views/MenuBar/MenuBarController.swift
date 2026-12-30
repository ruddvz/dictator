import AppKit
import SwiftUI

/// The menu bar item: the icon that shows what Dictator is doing, and the menu under it. It is
/// AppKit's own item, as SwiftUI's can only put a picture of fixed width at the top of its menu,
/// which stopped short of the right edge as soon as any row below was wider.
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let rows: DictatorMenu
    private let menu = NSMenu()
    private var item: NSStatusItem?
    private var shown: Look?

    /// What the icon looks like, so it is set only when that changes.
    private struct Look: Equatable {
        var state: MenuBarState
        var step: Int
    }

    init(model: AppModel) {
        self.model = model
        rows = DictatorMenu(model: model)
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
    }

    func install() {
        guard item == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.menu = menu
        self.item = item
        observe()
    }

    /// The level is read only while listening, and only as one of a few sizes.
    private func observe() {
        let look = withObservationTracking {
            let state = MenuBarState.current(model)
            return Look(state: state, step: state == .listening ? MenuBarIcon.step(level: model.audio.level) : 0)
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
        guard look != shown else { return }
        let changedState = look.state != shown?.state
        shown = look
        item?.button?.image = MenuBarIcon.image(look.state, step: look.step)
        guard changedState else { return }
        item?.button?.setAccessibilityLabel(look.state == .ready ? "Dictator" : "Dictator, \(look.state.title())")
        rows.refreshCard()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for row in rows.items() { menu.addItem(row) }
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        rows.highlightCard(item?.view is MenuCardView)
    }
}

/// The rows of the menu, made fresh each time it opens. A real macOS menu, so the app being typed
/// in keeps its cursor, and the keyboard and VoiceOver work.
@MainActor
final class DictatorMenu {
    private let model: AppModel
    private weak var card: MenuCardView?

    init(model: AppModel) { self.model = model }

    func items() -> [NSMenuItem] {
        let groups = [[cardRow()], recording(), lastDictation(), choices(), pages(), switches(), app()]
        var items: [NSMenuItem] = []
        for group in groups where !group.isEmpty {
            // A separator can stand in a menu only once, so each gap gets its own.
            if !items.isEmpty { items.append(.separator()) }
            items += group
        }
        return items
    }

    func refreshCard() { card?.content = cardContent }

    func highlightCard(_ isHighlighted: Bool) { card?.isHighlighted = isHighlighted }

    // MARK: Card

    /// What Dictator is doing, or how to start. A click opens the window.
    private func cardRow() -> NSMenuItem {
        let open: @MainActor () -> Void = { [model] in
            let state = MenuBarState.current(model)
            Self.show(state == .meeting || state == .savingMeeting ? .meetings : .dictation, in: model)
        }
        let content = cardContent
        let row = MenuRow(content.spoken, action: open)
        let view = MenuCardView(content: content, open: open)
        row.view = view
        card = view
        return row
    }

    private var cardContent: MenuCard.Content {
        let state = MenuBarState.current(model)
        return MenuCard.Content(state: state, title: state.title(), detail: state.detail(instruction: instruction),
                                words: model.usageLedger.days[UsageLedger.key(for: Date())]?.words ?? 0)
    }

    /// "Hold fn and talk", with whatever the key is.
    private var instruction: String {
        let holds = model.dictationShortcut.usesFunctionKey || model.dictationCaptureBehavior == .hold
        return "\(holds ? "Hold" : "Press") \(model.dictationShortcut.label) and talk"
    }

    // MARK: Record

    private func recording() -> [NSMenuItem] {
        let model = model
        let meeting = model.meetingNotes
        let isTranscribing = model.isFinalizingDictation || model.transcriber.isFinalizing
        let title = meeting.isCapturing ? "Stop Meeting and Save"
            : meeting.isFinalizing ? "Saving Meeting…"
            : meeting.isStarting ? "Cancel Meeting Start"
            : model.isFinalizingSelectedTextEdit ? "Finishing Voice Edit…"
            : model.isSelectedTextEditCapturing ? "Stop Voice Edit"
            : model.isStartingSelectedTextEdit ? "Cancel Voice Edit"
            : isTranscribing ? "Finishing Dictation…"
            : model.audio.isRunning ? "Stop Dictation" : "Start Dictation"
        var rows: [NSMenuItem] = [
            MenuRow(title, isEnabled: !meeting.isFinalizing && !isTranscribing) {
                if meeting.isCapturing || meeting.isStarting {
                    // stop() also cancels a meeting that is still starting.
                    meeting.stop()
                } else {
                    Task { await model.toggleDictation() }
                }
            },
        ]
        if !meeting.isCapturing {
            let isBusy = meeting.isStarting || meeting.isFinalizing || isTranscribing || model.audio.isRunning
            rows.append(MenuRow("Record Meeting", isEnabled: !isBusy) { model.startMeeting() })
        }
        return rows
    }

    private func lastDictation() -> [NSMenuItem] {
        let model = model
        guard !model.transcriber.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
        return [
            .sectionHeader(title: "Last Dictation"),
            MenuRow("Paste Again") { Task { await model.pasteLastDictationAgain() } },
            MenuRow("Copy") { model.copyDictationText() },
            MenuRow("Correct Last Dictation…") { model.correctLastDictation() },
        ]
    }

    // MARK: Choices

    /// Each with its current choice in the title.
    private func choices() -> [NSMenuItem] {
        let model = model
        let audio = model.audio

        let device = audio.devices.first { $0.id == audio.selectedDeviceID }
        let microphone = submenu("Microphone: \(Self.short(device?.name ?? "System default"))", rows: [
            MenuRow("System default", isOn: device == nil) { audio.selectedDeviceID = nil },
        ] + audio.devices.map { option in
            MenuRow(option.name, isOn: option.id == device?.id) { audio.selectedDeviceID = option.id }
        })
        microphone.isEnabled = !audio.isRunning && !audio.isStarting

        // The same on-device list as Settings, so any saved language shows as selected.
        let languages = (model.dictationEngine == .whisperKit ? [DictationLanguage.autoDetect] : []) + DictationLanguage.onDevice
        let language = languages.first { $0.identifier == model.dictationLanguage }?.name ?? model.dictationLanguage

        var engines: [(DictationEngine, String)] = [(.appleSpeech, "Apple Speech")]
        if model.parakeet.isDownloaded { engines.append((.parakeet, "Parakeet (fast)")) }
        if model.whisperFileTranscriber.selectedModelIsDownloaded {
            engines.append((.whisperKit, "WhisperKit (best accuracy)"))
        }
        let openDictationSettings: @MainActor () -> Void = {
            model.openSettings(.dictation)
            Self.showWindow(of: model)
        }

        return [
            microphone,
            submenu("Language: \(language)", rows: languages.map { option in
                MenuRow(option.name, isOn: option.identifier == model.dictationLanguage) {
                    model.dictationLanguage = option.identifier
                }
            } + [.separator(), MenuRow("More Languages…", action: openDictationSettings)]),
            submenu("Engine: \(model.dictationEngine.title)", rows: engines.map { engine, name in
                MenuRow(name, isOn: engine == model.dictationEngine) { model.dictationEngine = engine }
            } + (engines.count == DictationEngine.allCases.count ? []
                 : [.separator(), MenuRow("Download Speech Models…", action: openDictationSettings)])),
        ]
    }

    // MARK: The rest

    private func pages() -> [NSMenuItem] {
        let model = model
        var rows: [NSMenuItem] = [
            MenuRow("Show History") { Self.show(.dictation, in: model) },
            MenuRow("Transcribe a File…") {
                model.wantsFileChooser = true
                Self.show(.files, in: model)
            },
        ]
        if model.canRecoverLastRecording {
            rows.append(MenuRow("Recover Last Recording") { Task { await model.recoverLastRecording() } })
        }
        return rows
    }

    private func switches() -> [NSMenuItem] {
        let model = model
        return [
            toggle("Pause Shortcuts", \.isShortcutsPaused),
            model.pillHiddenUntil != nil
                ? MenuRow("Show Dictation Bar Now") { model.unhideFloatingPill() }
                : toggle("Show Dictation Bar", \.showsFloatingPill),
            toggle("Dictation Sounds", \.playsDictationSounds),
            toggle(model.audioDuckingMode == .duck ? "Lower Audio While Dictating" : "Mute Audio While Dictating",
                   \.mutesAudioWhileDictating),
        ]
    }

    private func app() -> [NSMenuItem] {
        let model = model
        return [
            MenuRow("Open Dictator") { Self.show(.dictation, in: model) },
            MenuRow("Settings…", key: ",") { Self.show(.settings, in: model) },
            .separator(),
            MenuRow("Quit Dictator", key: "q") { NSApp.terminate(nil) },
        ]
    }

    // MARK: Parts

    private func toggle(_ title: String, _ setting: ReferenceWritableKeyPath<AppModel, Bool>) -> NSMenuItem {
        let model = model
        return MenuRow(title, isOn: model[keyPath: setting]) { model[keyPath: setting].toggle() }
    }

    private func submenu(_ title: String, rows: [NSMenuItem]) -> NSMenuItem {
        let row = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        for item in rows { menu.addItem(item) }
        row.submenu = menu
        return row
    }

    /// A long device name is cut in the middle, so one microphone doesn't set the menu's width.
    nonisolated static func short(_ name: String, limit: Int = 26) -> String {
        guard name.count > limit else { return name }
        let half = (limit - 1) / 2
        return name.prefix(half).trimmingCharacters(in: .whitespaces) + "…"
            + name.suffix(half).trimmingCharacters(in: .whitespaces)
    }

    private static func show(_ screen: AppModel.Screen, in model: AppModel) {
        model.screen = screen
        showWindow(of: model)
    }

    private static func showWindow(of model: AppModel) {
        model.openMainWindow?()
        NSApp.activate(ignoringOtherApps: true)
    }
}

/// A menu row that runs a closure.
@MainActor
final class MenuRow: NSMenuItem {
    private let run: @MainActor () -> Void

    init(_ title: String, key: String = "", isOn: Bool = false, isEnabled: Bool = true,
         action: @escaping @MainActor () -> Void) {
        run = action
        super.init(title: title, action: #selector(MenuRow.choose), keyEquivalent: key)
        target = self
        state = isOn ? .on : .off
        self.isEnabled = isEnabled
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func choose() { run() }
}
