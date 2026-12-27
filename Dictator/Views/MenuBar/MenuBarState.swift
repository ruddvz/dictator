import SwiftUI

/// What the menu bar says Dictator is doing. The icon and the card at the top of the menu both
/// come from this, so they can't disagree.
enum MenuBarState: Equatable, CaseIterable {
    case ready, opening, listening, writing, meeting, savingMeeting, paused, attention

    @MainActor
    static func current(_ model: AppModel) -> MenuBarState {
        // Meetings record through their own audio service, so they are asked first.
        if model.meetingNotes.isCapturing { return .meeting }
        if model.meetingNotes.isFinalizing { return .savingMeeting }
        if model.audio.isRunning { return .listening }
        if model.isFinalizingDictation || model.transcriber.isFinalizing || model.isFinalizingSelectedTextEdit { return .writing }
        if model.isStartingDictation || model.audio.isStarting || model.meetingNotes.isStarting { return .opening }
        if model.isShortcutsPaused { return .paused }
        if model.dictationShortcutNeedsAttention { return .attention }
        return .ready
    }

    /// The card's line. Only `ready` plays; the rest say what is happening.
    func title(now: Date = Date()) -> String {
        switch self {
        case .ready: Wording.today(now)
        case .opening: "Opening the microphone…"
        case .listening: "Listening."
        case .writing: Wording.writing
        case .meeting: "Recording a meeting"
        case .savingMeeting: "Saving the meeting…"
        case .paused: "Shortcuts are paused"
        case .attention: "The dictation key needs a fix"
        }
    }

    /// `instruction` is how to start: "Hold fn and talk".
    func detail(instruction: String) -> String {
        switch self {
        case .ready: instruction
        case .opening, .listening, .writing, .savingMeeting: "Everything stays on this Mac"
        case .meeting: "Transcribing on this Mac"
        case .paused: "Turn them back on below"
        case .attention: "Click to see what it needs"
        }
    }
}
