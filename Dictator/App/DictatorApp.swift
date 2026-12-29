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
    }
}

/// The menu bar's own commands: Settings on ⌘, from anywhere in the app, a file to transcribe on
/// ⌘O, and the pages on ⌘1 to ⌘7. New Window is gone, as Dictator has one window.
private struct HubCommands: Commands {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        // The app's menus are made at launch, window or not, so the menu bar and the pill can open
        // the window even when a login launch never showed one.
        let _ = model.openWindow(with: openWindow)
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
    private lazy var menuBar = MenuBarController(model: model)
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
        menuBar.install()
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

extension AppModel {
    /// Keeps SwiftUI's way to open the window, for everything that isn't a view.
    func openWindow(with openWindow: OpenWindowAction) {
        openMainWindow = { [weak self] in
            self?.isHubWindowOpen = true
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
