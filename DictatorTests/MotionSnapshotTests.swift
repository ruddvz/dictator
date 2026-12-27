import SwiftUI
import XCTest
@testable import Dictator

/// Renders the stage in every state to PNG when TEST_RUNNER_DICTATOR_SNAPSHOT_DIR is set, so the silk
/// can be reviewed without speaking. Skipped otherwise.
@MainActor
final class MotionSnapshotTests: XCTestCase {
    func testRenderStage() throws {
        guard let dir = (ProcessInfo.processInfo.environment["DICTATOR_SNAPSHOT_DIR"] ?? ProcessInfo.processInfo.environment["TEST_RUNNER_DICTATOR_SNAPSHOT_DIR"]) else {
            throw XCTSkip("Set TEST_RUNNER_DICTATOR_SNAPSHOT_DIR to render the stage")
        }
        let size = CGSize(width: 820, height: 330)
        let states: [(name: String, level: Float, isWorking: Bool, status: String, line: String)] = [
            ("rest", 0, false, "Good morning. Ready when you are.", "Hold fn and talk."),
            ("waiting", 0, true, "One moment", "Opening the microphone…"),
            ("whisper", 0.15, false, "Listening on this Mac", "Listening."),
            ("live", 0.75, false, "Listening on this Mac", "Listening."),
            ("working", 0, true, "Almost there", "Writing it down…"),
        ]
        for state in states {
            for scheme in [ColorScheme.light, .dark] {
                let stage = VStack(alignment: .leading, spacing: Theme.s4) {
                    StageStatus(text: state.status)
                    Text(state.line).font(.display(58)).tracking(-1.4)
                    Button("Dictate") {}.buttonStyle(StageButtonStyle())
                }
                .padding(Theme.stagePadding)
                .frame(width: size.width - 40, height: Theme.homeStageHeight, alignment: .leading)
                .stage { SilkView(pattern: .home, energy: SilkView.energy(level: state.level), isWorking: state.isWorking) }
                .frame(width: size.width, height: size.height)
                .background(Theme.sheet)
                .environment(\.colorScheme, scheme)
                try render(stage, size: size, scheme: scheme,
                           to: URL(fileURLWithPath: dir).appending(path: "stage-\(state.name)-\(scheme == .dark ? "dark" : "light").png"))
            }
        }
    }

    private func render(_ view: some View, size: CGSize, scheme: ColorScheme, to url: URL) throws {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.contentView = hosting
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        window.orderFrontRegardless()
        hosting.layoutSubtreeIfNeeded()
        // The silk is drawn off the main thread and fades in; give it time to arrive.
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return XCTFail("render") }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        window.orderOut(nil)
        guard let png = rep.representation(using: .png, properties: [:]) else { return XCTFail("png") }
        try png.write(to: url)
    }
}
