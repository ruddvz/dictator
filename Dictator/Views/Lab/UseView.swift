import SwiftUI

/// Experimental motion-to-text use screen.
struct UseView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            PageColumn {
                PageHeader(title: "Silent Use",
                           subtitle: "Experimental motion commands. AirPods do not read lips; uncertain matches stay in Dictator.") {
                    if model.insertion.isEnabled {
                        StatusChip(title: model.silentTypesIntoFrontApp ? "Direct typing on" : "Direct typing off",
                                   icon: .shield, tint: model.silentTypesIntoFrontApp ? Theme.signal : Theme.ink2)
                    }
                }
                LabProgress()
                if !model.isMotionInferenceEnabled {
                    LabHero(symbol: "lock.shield", tint: Theme.finishing, title: "Silent Use is locked",
                            message: eligibilityMessage) {
                        Button(nextActionTitle, icon: .arrowRight) {
                            if model.motion.status != .streaming {
                                model.screen = .setup
                            } else if !meetsTemplateProtocol {
                                model.trainingCondition = .silent
                                model.screen = .train
                            } else {
                                model.trainingCondition = .silent
                                model.screen = .evaluate
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    } metrics: {
                        EmptyView()
                    }
                }
                transcriptPanel
                controls
                SettingsGroup(title: "Diagnostics") {
                    lastPredictionPanel
                }
            }
        }
    }

    private var eligibilityMessage: String {
        let needed = model.takesStillNeeded(condition: .silent)
        let words = model.dataset.vocabulary.count
        var training: String?
        if words < AppModel.minimumWords {
            let missing = AppModel.minimumWords - words
            training = "add \(missing) more \(missing == 1 ? "word" : "words") on Train"
        } else if !needed.isEmpty {
            let total = needed.reduce(0) { $0 + $1.needed }
            training = "record \(total) more silent \(total == 1 ? "take" : "takes") ("
                + needed.prefix(3).map { "\($0.word) \($0.needed)" }.joined(separator: ", ")
                + (needed.count > 3 ? "…" : "") + ")"
        }
        if model.motion.status != .streaming {
            return "Connect your AirPods" + (training.map { ", then \($0)." } ?? ".")
        }
        if let training {
            return training.prefix(1).uppercased() + training.dropFirst() + "."
        }
        if model.completeSessionCount(condition: .silent) < 2 {
            return "Record every word \(AppModel.sessionTakesPerWord)+ times in a second session (Train → New session), so one can be held out."
        }
        guard let result = model.silentEvidence else {
            return model.isCheckingSilentEvidence
                ? "Checking your silent takes…"
                : "Run Evaluate. It must beat chance and held-out sessions."
        }
        if !result.sessionHoldoutComplete || result.sessionHoldoutAccuracy == nil {
            return "Complete two sessions with at least three takes of every label in each before testing Silent Use."
        }
        if result.pValue >= 0.05 {
            return "The result isn’t clear of chance yet. Dictator won’t guess."
        }
        if let holdout = result.sessionHoldoutAccuracy, let baseline = result.sessionHoldoutChance, holdout <= baseline {
            return "Held-out sessions don’t beat the baseline yet. Record another session."
        }
        return "The evidence is incomplete. Check Evaluate."
    }

    private var meetsTemplateProtocol: Bool { model.meetsTemplateProtocol(condition: .silent) }

    private var nextActionTitle: String {
        if model.motion.status != .streaming { return "Connect AirPods" }
        if !meetsTemplateProtocol { return "Continue training" }
        return "Review evidence"
    }

    // MARK: Controls

    private var controls: some View {
        @Bindable var model = model
        @Bindable var capture = model.capture
        return SettingsGroup(title: "Capture") {
            SettingsRow(title: "Capture mode",
                        detail: model.useCaptureMode == .hold ? "Hold Control, or \(model.captureShortcut.label) here, for a trained motion pattern."
                            : "Starts on motion; it does not identify words from lip movement.") {
                MenuPicker(selection: $model.useCaptureMode,
                           options: CaptureController.Mode.allCases.map { ($0, $0.rawValue) })
                    .disabled(!model.isMotionInferenceEnabled)
            }
            GroupRow {
                if model.useCaptureMode == .hold {
                    HoldToCaptureButton(
                        title: "Test a movement",
                        shortcut: model.captureShortcut.label,
                        isCapturing: capture.isCapturing,
                        isEnabled: model.isMotionInferenceEnabled && model.motion.status == .streaming,
                        onBegin: capture.begin,
                        onEnd: capture.end)
                    if model.isMotionInferenceEnabled && model.motion.status == .streaming {
                        HeadStillnessIndicator(isMoving: capture.headIsMoving)
                    }
                } else if model.isMotionInferenceEnabled && model.motion.status == .streaming {
                    autoControls
                } else {
                    Label("Auto capture unlocks with the evidence and a live motion stream.", icon: .shield)
                        .font(.hkCallout)
                        .foregroundStyle(Theme.ink2)
                }
            }
            SettingsRow(title: "Type into the front app",
                        detail: model.insertion.isEnabled
                            ? (model.silentTypesIntoFrontApp
                                ? "Accepted predictions type into the front field. This experimental feature has not been validated for your setup."
                                : "Accepted predictions stay in Dictator. Enable direct typing only after testing it.")
                            : model.silentTypesIntoFrontApp
                                ? "Typing is off in Settings › Typing. Turn this off to clear the saved preference."
                                : "Turn on typing in Settings › Typing. Until then, words stay here.",
                        detailTint: model.insertion.isEnabled ? Theme.ink2 : Theme.finishing) {
                Toggle("", isOn: $model.silentTypesIntoFrontApp)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .tint(Theme.signal)
                    .disabled(!model.insertion.isEnabled && !model.silentTypesIntoFrontApp)
                    .accessibilityLabel("Type accepted silent predictions into the front app")
                    .accessibilityHint(model.insertion.isEnabled
                        ? "Turn on only after testing text insertion in this app."
                        : model.silentTypesIntoFrontApp
                            ? "Typing is off. Turn this switch off to clear the saved preference."
                            : "Turn on typing in Settings › Typing before enabling this option.")
            }
            SettingsRow(title: "Maximum distance", detail: "Lower is stricter.") {
                HStack(spacing: Theme.s2) {
                    Slider(value: $model.maxDistance, in: 0.2...4)
                        .frame(width: Theme.menuWidthCompact)
                        .tint(Theme.signal)
                        .accessibilityLabel("Maximum distance")
                    Text(String(format: "%.2f", model.maxDistance)).font(.hkCallout.monospacedDigit()).frame(width: Theme.valueWidth)
                }
            }
            SettingsRow(title: "Minimum confidence", detail: "Higher rejects more.") {
                HStack(spacing: Theme.s2) {
                    Slider(value: $model.minConfidence, in: 0...0.5)
                        .frame(width: Theme.menuWidthCompact)
                        .tint(Theme.signal)
                        .accessibilityLabel("Minimum confidence")
                    Text(String(format: "%.2f", model.minConfidence)).font(.hkCallout.monospacedDigit()).frame(width: Theme.valueWidth)
                }
            }
        }
    }

    private var autoControls: some View {
        @Bindable var capture = model.capture
        let scaleMax = max((capture.threshold ?? 0.05) * 2, 0.02)
        return VStack(alignment: .leading, spacing: Theme.s2) {
            HStack {
                Button(capture.isCalibrating ? "Calibrating… stay still" : "Calibrate") {
                    capture.calibrate()
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(capture.isCalibrating || model.motion.status != .streaming)
                if let floor = capture.noiseFloor {
                    Text(String(format: "floor %.4f", floor)).font(.hkCaption.monospacedDigit()).foregroundStyle(Theme.ink2)
                }
                Spacer()
                Circle()
                    .fill(capture.isCapturing ? Theme.signal : Theme.hairline)
                    .frame(width: Theme.dot, height: Theme.dot)
                Text(capture.isCapturing ? "Capturing" : "Listening")
                    .font(.hkCaption)
            }
            LevelMeter(value: capture.energy / scaleMax,
                       marker: capture.threshold.map { $0 / scaleMax },
                       tint: capture.isCapturing ? Theme.listening : Theme.finishing)
            LabeledContent("Trigger × floor") {
                HStack(spacing: Theme.s2) {
                    Slider(value: $capture.triggerRatio, in: 1.5...10)
                        .frame(width: Theme.menuWidthCompact)
                        .tint(Theme.signal)
                        .accessibilityLabel("Trigger ratio")
                    Text(String(format: "%.1f×", capture.triggerRatio)).monospacedDigit()
                }
            }
            .font(.hkCallout)
            if capture.noiseFloor == nil {
                Text("Calibrate first: keep still for 2 s so the detector learns your resting motion.")
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink2)
            }
        }
    }

    // MARK: Transcript

    private var transcriptPanel: some View {
        VStack(alignment: .leading, spacing: Theme.sectionTitleGap) {
            SectionTitle("Transcript") {
                Button("Clear", action: model.clearDecoded)
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(model.decoded.isEmpty)
            }
            Group {
                if !model.decoded.contains(where: { !isRest($0) }) {
                    Text(model.isMotionInferenceEnabled ? "Test a trained movement…" : "Pass the evidence checks to begin.")
                        .foregroundStyle(Theme.ink3)
                } else {
                    decodedText.textSelection(.enabled)
                }
            }
            .font(.hkDisplayBand)
            .frame(maxWidth: .infinity, minHeight: Theme.editorShort, alignment: .topLeading)
            .padding(Theme.cardPadding)
            .surface(.outlined)
        }
    }

    /// The "nothing" class is how stray movement is ignored; it never belongs in the transcript.
    private func isRest(_ word: DecodedWord) -> Bool {
        word.prediction.best?.label == TemplateClassifier.restLabel
    }

    private var decodedText: Text {
        model.decoded.filter { !isRest($0) }.reduce(Text("")) { text, word in
            let piece = Text(word.text + " ")
            return text + (word.prediction.accepted ? piece : piece.foregroundStyle(Theme.ink3))
        }
    }

    // MARK: Diagnostics

    private var lastPredictionPanel: some View {
        GroupRow {
            VStack(alignment: .leading, spacing: Theme.s2) {
                if let prediction = model.decoded.last?.prediction {
                    let worst = prediction.ranked.last?.distance ?? 1
                    ForEach(prediction.ranked) { candidate in
                        HStack {
                            Text(candidate.label).lineLimit(1).frame(width: Theme.s8, alignment: .leading)
                            LevelMeter(value: 1 - candidate.distance / max(worst * 1.2, 1e-6),
                                       tint: candidate == prediction.best ? Theme.signal : Theme.ink3)
                            Text(String(format: "%.2f", candidate.distance))
                                .font(.hkCaption.monospacedDigit())
                                .frame(width: Theme.valueWidth, alignment: .trailing)
                        }
                    }
                    Text(String(format: "Confidence %.2f, %@", prediction.confidence,
                                prediction.accepted ? "accepted" : "rejected"))
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                    if let issue = model.lastTakeIssue {
                        Label(issue.message, icon: .warning)
                            .font(.hkCaption)
                            .foregroundStyle(Theme.finishing)
                    }
                    SignalPlot(title: "Rotation rate", samples: model.lastSegment,
                               channels: SignalPlot.rotation, minScale: 0.05, height: Theme.s8)
                } else {
                    Text("After a capture, each word’s match distance shows here.")
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

}
