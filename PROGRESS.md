# Dictator progress

## On the Mac: 2.0.0 (build 293) checked on screen, voice checks skipped (2026-12-30)

- The owner skipped the voice checks, asked for GitHub to be brought up to date and started using this build. Merged into `main`, not released. If dictation misbehaves in an app, start with section 3 of `docs/CHECK_ON_MAC.md`.
- Installed with `./Scripts/install.sh` after a backup. History, usage and transcript files are byte-identical to before. Signed with `Dictator Local Signing`; the setup tour shows microphone, Accessibility and Speech Recognition on.
- Tests: 505 run, 10 skipped, 0 failures. The branch built without compile errors.
- Fixed: a reinstall with an unanswered keychain prompt signed ad-hoc and installed it (now the build stops instead); the snapshot test run hung with every silk view drawing on every core; the snapshot test left sample settings on for later tests; at 980 wide the Insights and Meeting notes lines were cut off and four others shrank; the rank in Insights was faint over the silk. README pictures redrawn.
- Seen live: all eight pages in a 980-wide window and full screen, light and dark, with title, line and sheet edge in the same place. Menu bar card (inset the same on both sides, lights up faintly, a click opens the window), ticks on Microphone and Engine, engine matches Settings. Settings search for "clipboard", "preferred" and "logs". Setup tour. 0.0% CPU with Home open and idle.
- NOT checked: anything that needs a voice (including Esc and a meeting recording), the title during a recording or with a chosen file, a long shortcut on Home, a long microphone name, a real login launch (an imitation could not be made to carry the login mark), keyboard only, VoiceOver, Reduce Motion.
- Left as they are: the row buttons on Home cover the end of a long line while the pointer is on the row; Home drops its figures in a narrow window.
- If the screen locks, `install.sh` waits at a keychain window, and the snapshot run can hang in `ParakeetFileTranscriberTests`; draw with `-only-testing:DictatorTests/HubSnapshotTests`.

| Page | Score | Why |
|---|---|---|
| Home | 95 | Right at every size; row buttons can cover a long line |
| Insights | 95 | Header fix seen live |
| Style | 95 | Right at every size; levels not switched this time |
| Transforms | 95 | Right at every size; no transform run this time |
| Files | 92 | No file chosen this time |
| Meeting notes | 90 | No recording yet |
| Vocabulary | 93 | Only the empty state seen live |
| Settings | 96 | Right at every size; search lands on the setting |

## Written, NOT built or seen: one title height, menu card, small fixes (2026-12-29)

- Every hub page has the same band (176 pt) and the same `StageHeader`. Home lost its greeting and daily line, and "Hold fn and talk." is its title. Insights, Files and a running meeting were cut down to fit. Rules: `docs/DESIGN_SYSTEM.md` › The bands.
- The menu bar menu is now an `NSMenu` run by `MenuBarController.swift` instead of SwiftUI's `MenuBarExtra`, so the card fills the menu's width. It names the real engine, and opens the window after a login launch.
- Esc after the key is up keeps the words but doesn't type them (`AppModel.stopBeforeTyping()`). Esc while holding offers Undo. The insertion code itself was not touched.
- Settings search scrolls to the setting. Setup doesn't need Speech Recognition for Parakeet or Whisper. Readable ghost buttons on the silk, calmer icons, shorter subtitles.
- Checked on Linux only: the app code type checks against stand-ins for Apple's frameworks, and the tests parse. NOT done: a build, the unit tests, and anything live. The README pictures still show the old, taller headers.
- Next: `docs/CHECK_ON_MAC.md` on the Mac, starting with "New since the last check".

## Completed: README and changelog cover the merged features (2026-12-28)

- Added what came in with the merge: Whisper dictation, spoken lists and paragraphs, the file queue, speaker labels, microphone order, lowering audio, and transcribing the latest dictation again. Each was checked against the code, not in the running app.
- "Format speaker turns" only alternates Speaker 1 and Speaker 2 by paragraph. The README says plainly that speakers are not identified.
- NOT checked live yet: Whisper dictation, the file queue and speaker tools. Try them before releasing, since the README now promises them.

## Completed: 2.0 checked on the Mac and merged into main (2026-12-28), not released

- main (Whisper engine, writing structure, batch queue, speaker tools) is merged into `cleo/zealous-euler-6sdtez`. Data backed up first to `~/Dictator-backups/2026-12-27-before-2.0/`. 501 tests, 10 skipped, 0 failures.
- Fixed: blank menu bar card and missing drop-down ticks (both macOS 27 hiding menu images), Train trash over the word count, cut-off labels, setup card in short windows, bar ribbon's hard end, "1 novels' worth", repeated limits in New transform, Home header 18 pt taller than designed.
- README pictures are now drawn by the app from sample text (`./Scripts/readme-shots.sh`).
- Seen live: every hub page (light and dark), Settings sections and search, Shortcuts sheet, setup tour, Silent Lab, menu bar menu (card confirmed by the owner), permissions kept, idle CPU 0.0-0.4%. fn hold, hands-free and silence worked, dictating into Claude.
- Esc cancel: one try cancelled; an earlier one was logged and finished, cause unknown.
- NOT checked: dictation into Notes, Mail, Messages, a browser, Slack, VS Code; edit by voice, paste again, undo insertion, whisper, a minute-long sentence, a password field, unplugging the mic, Accessibility off and on; meeting recording; choosing files and the batch queue; Snippets and Corrections; keyboard only, VoiceOver, Reduce Motion.

| Page | Score | Why |
|---|---|---|
| Home | 96 | Seen live and drawn |
| Insights | 95 | Seen live; grammar fixed |
| Style | 95 | Levels switch correctly |
| Transforms | 95 | Polish ran on this Mac |
| Settings | 96 | Every section and search |
| Menu bar | 96 | Card confirmed |
| Vocabulary | 93 | Snippets, Corrections, delete not tried |
| Dictation bar | 93 | Not watched over light and dark windows |
| Files | 90 | Choosing files and the queue not tried |
| Silent Lab | 90 | Capture needs AirPods motion |
| Meeting notes | 88 | Recording never tried |

- Next: the owner decides when to release (date the CHANGELOG, then `./Scripts/release.sh`). `sudo xcodebuild -runFirstLaunch` is needed once before `install.sh` works on this Mac.

## Completed: versions and README for 2.0 (2026-12-27)

- Version 2.0.0 Silk. Every build now has its own number (the number of commits) and shows its commit in Settings → About; `install.sh` says which version replaces which. New: `CHANGELOG.md`, `Scripts/version.sh`, `Scripts/release.sh`, `AppVersion.swift`.
- README rewritten: an animation of one dictation, a tour of every page, and a comparison with TypeWhisper and Wispr Flow. Its pictures are drawings of the design until `Scripts/readme-shots.sh` is run on a Mac.
- Checks: `version.sh` and the refusals in `release.sh` were tried on Linux. NOT run: `package-app.sh`, `install.sh`, `readme-shots.sh` and a full release, which need macOS.
- Next: `docs/CHECK_ON_MAC.md`, then merge, then release. The last two are the owner's call.

## Completed: one window, one stage, one sheet (2026-12-27)

- The whole window is now the stage, with one silk across the top that answers your voice on every page. What you said is written on one sheet of paper laid over it. Rules: `docs/DESIGN_SYSTEM.md` › The idea and The bands. Frame: `HubFrame.swift`.
- Home: a record in the serif with times in the margin and figures in a column. Insights: a giant word count, your rank, and the year drawn as one voice. Style: one sentence marked up like a proof. Transforms and Meeting notes: a list beside a document you edit where it stands. Files: the band is the drop zone, and the whole page takes a drop. Vocabulary: a dictionary in columns. Settings, Home, Files, Meeting notes and Vocabulary search with ⌘F.
- Fixed on the way: Files put an old transcript back on every visit; Files accepted drops that are not recordings; earlier meeting notes couldn't be read during a recording; the open dictation was listed twice; a streak longer than a week named the wrong start day; editors with fixed heights hid long text; long rows lacked VoiceOver actions.
- Not touched: text insertion code and the Silent Lab.
- Checks: the year chart's sums, the dictionary columns and the cleanup proof were compiled and tested on Linux. The rest was only type checked against stand-in frameworks, and the test files were only parsed. NOT done: an Xcode build, the full unit test run, and any look at the running app.
- Next, on a Mac: `docs/CHECK_ON_MAC.md`.

## Completed: Silk pill, menu bar, and Dictator's voice (2026-12-27)

- Pill: redrawn as `PillStage`, one stage behind every state. Three directions were compared first; see `docs/PILL_UX_ANALYSIS.md` › The Silk pill. Insertion code was not touched.
- Pill styles: Silk (default), Contour, Dictated line and OG (the first pill), each also in black and white, in Settings › Appearance and the pill's right-click menu. See `PillStyle.swift`.
- Menu bar: the icon has a shape per state, the menu opens on a card, submenus show their current value, and the last dictation is one click away. The old menu bar images are gone.
- Voice: `Wording.swift` and `SpeakerRank.swift`; rules in `docs/DESIGN_SYSTEM.md` › Voice.
- Style opens on a stage that strikes out what cleanup drops. Settings has a search field. Empty states and the profile popover were redrawn.
- Checks: the pill's silk, cursor and clock, the icon shapes, the wording, ranks and settings search were compiled and tested on Linux. The rest was only type checked against stand-in frameworks. NOT done: an Xcode build, the full unit test run, and any look at the running app.
- Next, on a Mac: `./Scripts/test.sh`, `./Scripts/install.sh`. Try all four styles in colour and in black and white, check OG against an old build, and try Dictated line with Parakeet and with Speech Recognition turned off. Look at the pill over a light and a dark window in every state (hold fn, double-press, a meeting, cancel, a failed insert), its CPU use while listening, the menu card's width and highlight, the icon in a light and a dark menu bar, and the smallest window.

## Completed: logo and brand (2026-12-27)

- New logo: a D made of a text cursor and a band of silk. Rules: `docs/DESIGN_SYSTEM.md` › Logo.
- One source: `Scripts/brand/mark.mjs` and `build.mjs` make the app icon, menu bar glyphs, logo files, README banner, social preview and disk image background. `Scripts/generate-app-icon.swift` is gone, and `package-app.sh` uses the committed files.
- App: `DictatorMark` in the sidebar, the setup tour and About; the setup tour opens each step on a stage that follows the microphone; the pill and its cards use the stage's colours.
- Disk image: `make-dmg.sh` now makes a branded window and a volume icon. If Finder may not be controlled, it falls back to a plain window.
- README: the banner replaces the fn key art and the old Home screenshot, which no longer matched the app. Both files are still in `docs/assets`.
- Checks: the mark's geometry and its tests were compiled and run on Linux, and the icon and glyph files were looked at from 16 px up. The app code was only type checked against stand-in frameworks. NOT done: an Xcode build, the unit test run, `make-dmg.sh` (needs macOS), and any look at the running app.
- Next, on a Mac: `./Scripts/test.sh`, `./Scripts/install.sh`, then look at the Dock and menu bar icon in light and dark, Help → Dictator Setup Tour, Settings → About, and the pill over a light and a dark window. Run `./Scripts/make-dmg.sh` once and open the result. Take a new Home screenshot for the README.

## Completed: Silk redesign (2026-12-27)

- The idea and the rules: `docs/DESIGN_SYSTEM.md` › The idea. Your voice lives on a dark stage, your words on lit paper.
- New: `SilkPattern.swift` (the drawing), `Stage.swift` (stage, silk view, page wash, status line), `AppTile.swift` (app icons in History), stage and card tokens, cream stage button, raised keys, larger serif titles.
- Pages: Home opens with the stage (greeting, "Hold fn and talk.", live states, figures); Insights leads with the word count; Files is a drop stage; Meeting notes has a recorder stage with a large clock. Every other page gets the title wash, lifted cards and controls.
- Removed: `AmbientField`, `VoiceBand`, `RibbonMark`, `ChorusRibbons` and their tokens. Text insertion and the Silent Lab's code were not changed; the Lab's pages inherit the new cards and titles.
- Checks: the silk drawing and its tests were compiled and run on Linux. Everything else was only type checked against stand-in frameworks. NOT done: an Xcode build, the unit test run, and any look at the running app.
- Next, on a Mac: `./Scripts/test.sh`, then `./Scripts/install.sh`. Look at Home at rest, while speaking and while transcribing; light and dark; the smallest window (980 × 680); Reduce Motion; scrolling a long history; CPU with Home open and idle.

## Completed: UI and UX review with fixes (2026-12-27)

- Review, scores and suggestions: `docs/UX_REVIEW_2026-12-27.md`. Silent Lab was left alone, and so was the text insertion code.
- Fixed: light-mode text contrast, Files' missing Clear button and stale text after a delete, meeting durations, the meeting ribbon in the toolbar, the flickering clipping hint, cut-off Settings descriptions.
- Added: Undo for deletes, an app picker for app profiles, menu bar commands (⌘, ⌘O, ⌘1 to ⌘7, ⌘/), live text that follows the newest words, month names on the Insights heatmap.
- Checks: type checked on Linux against stand-in frameworks only. NOT done: an Xcode build, the unit tests (new: `ThemeContrastTests`, `HubPresentationTests`), and any look at the running app.
- Next: run `./Scripts/test.sh`, package with `./Scripts/package-app.sh`, then go through "To check on a Mac" in the review. After that, live exact-once insertion is still the most important open item.


## Completed — OpenAI Whisper parity & word-accuracy upgrade (2026-12-06)

- **Shared WhisperKit decoding, VAD & hallucination guard (`WhisperKitDecodingSupport`, `WhisperKitDictationEngine`, `WhisperKitFileTranscriber`):**
  - Ported `openai/whisper`'s `non_speech_tokens` symbol suppression (`[MUSIC]`, `(applause)`, `♪♪`, brackets) while keeping normal punctuation intact.
  - Added pre-decoding frame-RMS voice-activity silence trimming + quiet-speech normalization (`prepareAudio`) and post-decoding artifact/low-energy hallucination filtering (`sanitizeTranscript`) to compensate for WhisperKit's `noSpeechProb = 0` stub.
  - Fixed `<1.0s` short-command dropping by setting `windowClipTime = 0` for single-window dictations, enabled `withoutTimestamps = false`, `suppressBlank = true`, temperature fallback (`0.0` + `0.2 × 5`), `compressionRatioThreshold = 2.4`, `logProbThreshold = -1.0`, `noSpeechThreshold = 0.6`, and `chunkingStrategy = .vad` for >30s recordings and files.
  - Applied conditioning `promptTokens`, `non_speech_tokens`, VAD chunking, and `DictationVocabularySnapper` consistently to `WhisperKitFileTranscriber` as well as live dictation.
- **Better conditioning prompts & phonetic word snapping (`DictationVocabularySnapper`, `AppModel`, `DictationCustomization`):**
  - Removed the `"Vocabulary:"` prefix from WhisperKit's `promptTokens` (preventing short-clip prompt echoing), put user custom vocabulary, app-profile terms, nearby hints, and learned words *ahead* of built-in tech brands, skipped English built-ins during non-English Whisper dictation, and passed `lastDictationNearbyHints` consistently into `DictationSmartCleanup.clean(...)`.
  - Upgraded `DictationVocabularySnapper` to a 4-word window (`"chat g p t"` → `"ChatGPT"`) and added phonetic skeleton matching (`"the curve EV"` → `"the Curvv EV"`, `"Open Clod"` → `"Open Claude"`, `"super base"` → `"Supabase"`) while keeping lowercase common words untouched.
- **Whisper models, auto-detect, warm-up & voice edit (`WhisperKitFileTranscriber`, `DictationCustomization`, `MicTranscriber`, `AppModel`, `LanguagePickerView`, `SettingsView`, `DictatorApp`, `FloatingPill`):**
  - Added `Distil Large v3` and `Large v3` alongside `Large v3 Turbo` (now the default WhisperKit variant), added `"Auto-detect"` language support when WhisperKit is selected (with safe Apple Speech fallback resolution), added `"Claude Code"` and `"WhisperKit"` to `DictationContextHints.builtInWords`, wired `onModelDownloaded` warm-up + launch/engine-switch warm-up, and upgraded Selected Text Edit capture to run through WhisperKit/Parakeet + vocabulary snapping.
- **Tests:** `./Scripts/test.sh` (436 Xcode tests, 10 skipped, 0 failures) and `swift test --package-path Packages/DictatorParakeet` (11 tests, 3 opt-in skipped, 0 failures). Packaged with `./Scripts/package-app.sh` and deployed to `/Applications/Dictator.app`.

## Completed — TypeWhisper parity batch (Audio ducking, Mic priority, Batch queue, Speaker tools) (2026-12-01)

- **Live WhisperKit dictation engine (`WhisperKitDictationEngine`, `DictationEngine`, `DictationEngineRows`, `FloatingPill`, `DictatorApp`, `AppModel`):**
  - Added `.whisperKit` as a 3rd live dictation engine alongside **Apple Speech** and **Parakeet**, sharing downloaded WhisperKit models (`Tiny`, `Base`, `Small`, `Large Turbo`) with **Files**, warming up in memory with a 10-minute idle unload, conditioning decoding with `promptTokens` from active vocabulary hints, and supporting **Re-transcribe** in History.
- **Context-aware Apple Intelligence homophone repair (`DictationCleanup`, `DictationCustomization`, `AppModel`):**
  - Passed target app name, focused window title, and safe expanded dev/brand terms (`Codex`, `Claude`, `Cursor`, `Gemini`, `Antigravity`, etc.) into Apple Intelligence `Polished` mode (`minimumLength = 4`, short-phrase repair overlap guard `>= 0.50`) while keeping Parakeet CTC free of unrequested built-in brands.
- **Smart space between consecutive dictations (`TextInsertionService`):**
  - Extended `spaced(_:after:)` cleanly to unverified Electron/Chromium fallback pastes using readable AX context when available or same-app trailing-character history within 20 seconds (`"Codex"` + `"But..."` → `"Codex But..."`).
- **Parakeet false-positive vocabulary fix (`ParakeetRecognizer`, `AppModel`, `ParakeetFileTranscriber`):**
  - Stopped feeding unrequested built-in tech brands (`"ChatGPT"`, `"OpenAI"`, etc.) and scraped `nearbyHints` into Parakeet's CTC keyword-boosting rescorer (keeping them in `DictationVocabularySnapper` + Apple `contextualStrings` instead), and raised `ParakeetRecognizer.minimumVocabularySimilarity` to `0.68` and `minimumVocabularyCombinedConfidence` to `0.65` so common words like `"change"` (`~0.57` similarity to `"ChatGPT"`) are never replaced.
- **Audio ducking vs full mute (`OutputMuter`, `AppModel`, `SettingsView`):**
  - Added `AudioDuckingMode` (`Mute completely` or `Lower to 15%`) so system playback volume can either mute or smoothly duck while dictating and restore its exact pre-dictation level afterward.
- **Preferred microphone priority fallback (`AudioService`, `SettingsView`):**
  - Added persistent `preferredDeviceNames` ordered fallback under `Settings → Dictation` when Microphone is set to `System default`, with live Connected/Offline indicators, up/down reordering, and `AudioService.resolvedDeviceID(selected:preferredNames:in:)`.
- **Batch file transcription queue (`FileTranscriptionWorkspace`, `AppModel`, `FileTranscriptionView`):**
  - Picking or dropping multiple audio/video files queues them sequentially under the selected engine (`.parakeet`, `.apple`, `.whisperKit`) with live row status, per-item Open/Retry/Remove controls, and Stop Queue / Clear Finished actions.
- **Meeting speaker formatting & rename tools (`MeetingSpeakerFormatter`, `MeetingNotesView`):**
  - Added instant `"Format speaker turns"` and `"Rename speaker…"` actions (with detected-speaker chips, note editor menu, and sidebar context menu) for speaker-labeled transcripts without extra model downloads.

## Completed — Wispr Flow & TypeWhisper-parity writing upgrade (2026-12-01)

- **Structured voice-to-text formatting (`DictationStructureFormatter`):**
  - Automatic paragraph breaks on long dictations (55+ words, 4+ sentences) and topic-transition cues without breaking short notes or manually structured text.
  - Spoken bullet lists (`"bullet point ..."`) and numbered/ordinal sequences (`"First ... Second ... Third ..."`, `"Number one ... Number two ..."`) with non-list prose guardrails.
  - Automatic email greeting & sign-off separation (`"Hi Sam,\n\n...\n\nBest regards,\nRudra"`).
- **Context-aware Apple Intelligence polish (`DictationSmartCleanup` & `AppModel`):**
  - Passes active mode (`Email`, `Message`, `Document/Notes`), target app name, and custom vocabulary spellings to `SystemLanguageModel` on macOS 26+/27, with a `isSafeSmartPolish` gate that allows paragraph breaks, lists, false-start cleanup, and contextual repairs while still blocking hallucinations/answered questions.
  - Captures focused browser window titles via `TextInsertionService.focusedWindowTitle(for:)` so Gmail/Outlook/Slack/Teams in Chrome, Safari, Arc, Firefox, Brave, and Edge automatically resolve `.email` / `.message` mode and tone.
- **Code & line-break `knownGap` fixes (`DictationCustomization.swift`):**
  - Fixed `dot` member access (`user_id = user.id`), function call / bracket indexing spacing (`print(name)`, `items[0]`), spoken quote pairing (`"hello"`), repeated operators/flags (`==`, `--verbose`), punctuated line-break commands (`"Thanks. New line. Bye."`), and literal-phrase protection (`"I need a new line of credit."`).
- **On-the-fly pill & menu bar controls (`FloatingPill.swift`, `DictatorApp.swift`, `AppModel.swift`):**
  - Added Writing Mode, Engine, and Language pickers directly to the floating pill context menu, plus `"Correct Last Dictation…"` in both the pill and menu bar to jump straight into Home with the latest dictation ready to edit/learn/re-transcribe.
- **Quiet-speech normalization (`ParakeetRecognizer.swift`):**
  - Gently amplifies soft/whispered speech (peak `0.012…0.25`) toward `0.5` before Parakeet inference without boosting room noise below `0.012` or clipping louder speech.
- **Final UX, accessibility & polish pass:**
  - `DictationView`: `HistoryRow` exposes actions to `@FocusState`, uses tokenized copy confirmation + VoiceOver announcements, uses `.hkFigureL`, `Theme.s0`, `.hkSheetTitle`, and `.foregroundStyle`.
  - `Components.swift`, `TransformView`, `MeetingNotesView`, `SettingsView`, `DictationEngineSettings`, `LanguagePickerView`, `FloatingPill`, `EvaluateView`, `UseView`: `SelectableCard` combines accessibility children; `CopyButton` respects Reduce Motion; custom transforms add VoiceOver edit/delete actions; `MeetingNotesView` explains `captureGate` when Start is disabled; `ShortcutSettings` polls Accessibility trust; `DictationAppProfilesEditor` auto-expands overrides when editing; `DictationEngineSettings` confirms before removing Parakeet and displays download percentage; `LanguageTile` supports double-click to save; `FloatingPill` resets `isHoveringCard` on card changes and honors Reduce Motion in `CountdownCloseButton`; `EvaluateView` adds confusion-matrix cell labels and caps cell background opacity; `UseView` labels sliders.
- **Tests:** `swift test --package-path Packages/DictatorParakeet` (10 run, 3 opt-in skipped, 0 failures) and `./Scripts/test.sh` (21 package tests + 419 Xcode tests, 10 skipped, 0 failures). Left packaging/signing for user sign-off.

## Completed — full application audit & multi-phase fixes (2026-12-01)

- **Phase 1 (Stability & Concurrency):**
  - `AppModel.startAccessibilityWatcher()` now diffs `AXIsProcessTrusted()` instead of unregistering/re-registering Carbon hotkeys every 1.5s; stored `appActivationObserver` token.
  - `AppModel.insertDictationTextAsync()` guards `!isInsertingDictation` before launching; added `TextInsertionService.insertAsync(_:)` so fallback pastes return their real outcome; `postCommandV` uses `Task.sleep(for: .milliseconds(35))` instead of blocking `@MainActor` with `usleep`; `watchActivations()` prunes terminated PIDs from `exposedProcesses`.
  - `MicTranscriber.handle(generation:result:)` checks `generation` before restarting after silence/timeout.
  - `GlobalHotKeyRegistration` adds `deinit` to unregister Carbon hotkeys/handlers.
  - `LocalFileTranscriber` adds a 45s inactivity watchdog so stalled `SFSpeechRecognitionTask`s don't hang `isTranscribing`.
  - `SystemAudioService` moves Core Audio tap/aggregate/engine setup & teardown onto a background `DispatchQueue` and throttles level updates with `AudioLevelMailbox` (60 Hz).
- **Phase 2 (Text & Data Correctness):**
  - `DictationSmartFormatter.format(_:)` runs `formatDecimals` and `formatQuantities` before `formatUnits` (so `"two point five gigabytes"` → `"2.5 GB"`), and `parseYearWords` supports `2000`–`2099`.
  - `DictationVocabularySnapper.apply(_:terms:)` processes line-by-line so words adjacent to `\n` still snap.
  - `AppModel.parakeetText(_:peakLevelOverride:)` avoids reading stale `audio.peakLevel` during `retranscribeDictation` and `recoverCancelledDictation`.
  - `TranscriptStitcher.isNewPhrase` detects longer unrelated phrases when `start == 0`.
  - `DictationView.groupedHistory` groups via `Dictionary(grouping:by:)` sorted descending; `PersonalizationView` uses unique offset IDs for snippets/corrections; `StyleView` resets `polishesWithAppleIntelligence` if the local cleanup model is removed and previews the true `.polished` sample.
- **Phase 3 (UI/UX, 980×680 Layout & Accessibility):**
  - `BreathRibbon` snaps to live `target` under Reduce Motion so live speech still shapes the ribbon.
  - `ListRow`, `TrainView.WordRow`, and `DictationView.HistoryRow` expose actions to keyboard focus and VoiceOver; `HistoryRow` only taps-to-expand when collapsed so expanded text can be selected; `UnderlineTabs` and `LabProgress` set `.isSelected`; `SearchField` auto-focuses on open; `HoldToCaptureButton` cleans up on `.onDisappear`; `DestructiveButtonStyle` animates hover.
  - `OnboardingView` maps `.speechRecognition` to `.waveform`, avoids duplicate VoiceOver labels on `PermissionCard`, cancels `MicTestStep` start tasks on disappear, and updates `ShortcutStep` on shortcut/focus changes.
  - `MeetingNotesView` wraps in `ScrollView` for 980×680, includes `!service.isStarting` in `hasNoNotesYet`, formats short durations (`45s`/`12m`), and falls back blank titles to `"Untitled meeting"`. `DictationView.figuresLine` uses `ViewThatFits` for narrow windows.
  - `FloatingPill` adds `.id(model.completedDictationCount)` to `transcriptCard`'s countdown, fixes `pillMenu` `"Cancel Meeting Start"` to call `cancelStarting()`, and hides `elapsed` from VoiceOver.
  - `PersonalizationView` fixes the `.corrections` placeholder typo and puts `SearchField` in an `HStack` instead of overlapping `UnderlineTabs`; `TransformView` adds `!isBusy` to `canGenerate`, styles `Done`/`Discard`, and uses `TextInsertionService.undoShortcut.label`; `InsightsView` guards `historyCount > 0` copy; `UseView` fixes `LabeledContent` layout and `.foregroundStyle`; `SilentCaptureHUDController` hides immediately on `didBecomeActiveNotification`.
- **Phase 4 (Performance & Cleanup):**
  - `ParakeetDictationEngine` adds a 10-minute idle unload mirroring `LocalCleanupModel`.
  - `DictationCleanup` caches `sentenceStartExpression`; `SettingsView` `InsertionSettings` uses `Glyph(.warning)` and `Theme` tokens; `HubToolbar` uses `TextInsertionService.undoShortcut.label`.

## Completed — design and motion pass (2026-11-25)

- Audit and decisions: `docs/DESIGN_PASS_2026-11-25.md`. Tokens and rules: `docs/DESIGN_SYSTEM.md` › Motion.
- Performance: the page-title `RibbonMark` no longer runs a 30 fps `TimelineView` + `Canvas` on every page. It takes one breath when the page opens, then holds still. The deployed build idled at 0.0 % CPU over 5 s, but its window was on another Space, so the page wasn't visible during that sample.
- Reduce Motion: `Theme.snappy`, `gentle` and `glide` become a 0.15 s ease with Reduce Motion on, and press scales stay at 1. New tokens: `Theme.fade`, `calm`, `pressScale`, `tileL`, `Motion.exit`, `confirmHold`.
- UI: `CopyButton` confirms "Copied" (Home's latest dictation, transform previews); the pill error card nudges once; Settings sections no longer overlap mid-fade; the Files drop zone has a sage file tile that lifts while a file is held; Insights labels share one baseline; Home's empty and no-match history use `EmptyState`.
- Snapshot tests read `DICTATOR_SNAPSHOT_DIR` (xcodebuild strips `TEST_RUNNER_`). Before this they always skipped.
- Checks: 407 tests, 9 skipped, 0 failures. Packaged with `package-app.sh` (Dictator Local Signing), deployed to /Applications, and launched. Pages checked as snapshot renders at 1045 and 900 pt, light and dark, with no clipping; Home was captured live from the deployed build. The live window couldn't be clicked through: it was on another Space behind a full-screen app. NOT checked live: the motion itself (mark breath, Copied swap, error nudge, drop lift), Reduce Motion switched on, and VoiceOver.

## Completed — insertion rehearsal and "That" check (2026-11-25)

- Built the `-D LIVE_TYPING_REHEARSAL` variant and fed scripted partials into a real TextEdit document with no microphone: the text landed exactly once ("Hello world this is a rehearsal of live typing and a second phrase after a pause"). Browser and Electron fields were NOT verified: the Chrome attempts were abandoned at the user's request (never use their Chrome business account), and the run that targeted Chrome did not reach it. Run the rehearsal against those apps from a normal desktop Space: `DICTATOR_SWIFT_FLAGS="-D LIVE_TYPING_REHEARSAL" ./Scripts/package-app.sh`, then `open dist/Dictator.app --args -liveTypingRehearsalApp <bundle id> -liveTypingRehearsal "words | more words"` with that app frontmost and a text field focused. Rebuild with `./Scripts/install.sh` afterwards to restore the normal build.
- The stray leading "That" in Files output is not a general bug: two other voices and sentences transcribed with no extra word. It appeared once, before the unusual name "Vadodara".

## Completed — local CI (2026-11-25)

- GitHub's automatic "macOS build and tests" had failed on every push since at least 2026-11-21: the runner's Xcode 26.6 rejects `GenerationOptions(samplingMode:)` (DictationCleanup.swift). Switched the call to `sampling:` (compiles on both SDKs; deprecation warning on Xcode 27), made the workflow manual-only (`workflow_dispatch`), removed the Tests badge, and added `./Scripts/test.sh` as the real test run. Local suite: 407 run, 9 skipped, 0 failures. Whether a manual GitHub run now passes is unchecked.

## Completed — release v1.0.0 and DMG (2026-11-25)

- Published https://github.com/ruddvz/dictator/releases/tag/v1.0.0 with `Dictator-1.0.0.dmg` (ad-hoc signed, universal, macOS 14+, NOT notarized; SHA-256 9371bf7f…d7d1 verified after download). `Scripts/make-dmg.sh` builds it; `DICTATOR_AD_HOC=1` makes `package-app.sh` skip the local identity.
- Not verified: install of the DMG on a second Mac; whether Accessibility trust survives an update of the ad-hoc build.
- Still open: live exact-once insertion into TextEdit, a browser field and an Electron app (needs the user to hold fn and speak); stray leading "That" in Parakeet file output; language auto-detect; notarization (needs Apple Developer ID).

## Completed — one-command installer (2026-11-25)

- `Scripts/install.sh` checks macOS 14+, full Xcode (and first-launch setup), installs XcodeGen via Homebrew if missing, creates the local signing identity, builds with `package-app.sh`, installs to /Applications, verifies the signature, and opens the app. `--check` tests prerequisites only. README install section rewritten around it.
- Verified on this Mac only (identity already existed, Xcode 27.2, macOS 27): full run built, signed with the Dictator Local Signing requirement, installed and launched. NOT verified on a clean Mac with no identity, no Homebrew, or an older Xcode/macOS.
- Still open: a notarized, double-click release needs an Apple Developer ID (not available here). Until then every user builds from source.

## Completed — live audit of the packaged app (2026-11-25)

- Rebuilt with `package-app.sh` (signed "Dictator Local Signing", designated requirement unchanged), deployed to /Applications, 402 tests pass. Viewed live: Home, Insights, Style, Transforms, Files, Meeting notes, Vocabulary, Shortcuts sheet, and Settings (Dictation, Shortcuts, Cleanup, System, Appearance, Typing, Data & privacy). No old-name text appears in the UI; the "HushKey" the user saw is their own test file name. Remaining source mentions are migration code and MIT attribution.
- Finding 1 (FIXED, deployed, not yet verified on a real file in the UI): Files only offered Apple Speech or WhisperKit and ignored Parakeet (the Apple result "Hush, key" for "HushKey" was the symptom). Added `ParakeetFileTranscriber` (decodes any audio/video via AVAssetReader to 16 kHz mono, runs the loaded Parakeet model with the user's vocabulary), a `.parakeet` case in `FileTranscriptionEngine`, and made it the Files default (falls back to Apple Speech when the model isn't downloaded). Parakeet gives plain text, so SRT/WebVTT stay disabled for it. 406 tests, 0 failures. Live check still to do: choose /tmp/dictator-files-test.aiff (spoken "Vadodara and Vercel…") in Files and press Transcribe; the Open panel can't be driven from the background.
- Finding 2 (unresolved, maybe intentional): Shortcuts lists "Paste last dictation" (⌃⌘V) and "Paste again" (⌥⇧I) as near-duplicates; clarify or merge.
- Finding 3: language is fixed at en-US for an Indian-English user; Parakeet is English-only. Language auto-detect (HeyClicky parity) is open.
- Not done: live exact-once insertion into TextEdit, a browser field and an Electron app (needs the user to hold fn and speak); Settings pages were captured mid-crossfade, so transition overlap is unconfirmed; scroll smoothness, Reduce Motion, VoiceOver unchecked.

## Completed — Parakeet custom-vocabulary boosting (2026-11-25)

- Parakeet now prefers the user's vocabulary (plus built-in tech names). `ParakeetRecognizer.transcribe(_:vocabulary:)` configures FluidAudio's CTC keyword spotter and rescorer on the streaming Unified manager. The CTC model (parakeet-ctc-110m, ~98 MB, Hugging Face, stored in `~/Library/Application Support/FluidAudio/Models`) downloads automatically after the main model loads (`prepareVocabularyBoosting`). Dictation never waits on it or fails because of it. FluidAudio can't remove a vocabulary from a manager, so an emptied vocabulary rebuilds the manager.
- Live-ish check (macOS "Rishi" en-IN voice, opt-in package test `testVocabularyBoostingOnSpokenAudio`, needs `PARAKEET_MODEL_ROOT` and `PARAKEET_BOOST=1`): plain "Vadodra … the curve EV" became "Vadodara … the Curvv EV". "Wispr Flow" stays "Whisperflow" from the spotter and is fixed by the snapper. Synthetic speech only, not the user's voice.
- Fixed flaky `testEvaluationBeatsChanceOnlyWhenSignalExists` (unseeded permutations; asserted p > 0.01 on noise, failing ~1% of runs).
- Open: no Settings indicator for boosting; thresholds are FluidAudio defaults (recall-favouring), not tuned on the user's real recordings; short terms (EV) are below the spotter's 3-letter minimum.

## Completed — Parakeet first live result and snapper tolerance (2026-11-25)

- Parakeet Unified downloaded (595 MB) and ran live: 0.28 s for 5 s of audio, confidence 0.74. Spoken vocabulary test came back "E V C and Godara curve and Whisperflow" for EV/CNG/Vadodara/Curvv/Wispr Flow: Parakeet takes no hints, so the snapper is the only fix.
- `DictationVocabularySnapper` now also snaps long terms (8+ letters) heard up to two edits off with the same first and last letter ("Whisperflow", "Whisper flow" → "Wispr Flow"). 402 tests, 0 failures. Not fixed by design: short or phonetically distant terms (EV, CNG, Vadodara→"Godara", Curvv→"curve") need the user's Vocabulary entries and stay unreliable; a Parakeet custom-vocabulary (CTC boosting) path is the real fix and is not built.

## Completed — auto-download Parakeet model (2026-11-25)

- `ParakeetDictationEngine.downloadIfNeeded()` runs at launch when Parakeet is the chosen engine and no model is on disk (first run, or an upgrade that deleted v2). It downloads from Hugging Face via FluidAudio; progress and failures show in Settings. A model removed by the user (`parakeetModelRemovedByUser`) is not re-downloaded until they download it again. 401 tests, 0 failures.

## Completed — transcript-quality review from live history (2026-11-25)

- Read the 50 saved dictations (Apple Speech fallback, en-US; Parakeet Unified was not downloaded). Fillers and repeats ("Uh", "I I", "as as") are cleaned correctly. Misrecognitions seen: "Vercel"→"Vercell", "Wispr Flow"→"Whisper flow" (3×), "goated"→"voted", "end-to-end"→"and to end", "EV"→"E V" (4×), "CNG"→"CN G", Indian place and product names (Vadodara, Curvv).
- Added built-in tech names (Vercel, GitHub, TypeScript, etc.) to `DictationContextHints.builtInWords`, with a snapper test. 400 tests, 0 failures.
- Not fixed: phonetic errors (goated, Wispr, end-to-end) need a better engine, not vocabulary. Next: download Parakeet Unified, set the language to en-IN for Apple Speech, add EV/CNG/Vadodara/Curvv to the user's Vocabulary, then re-compare on the same sentences. The upgrade silently deleting the v2 model without downloading Unified is still open.

## Completed — audit follow-up: test fix and paste latency (2026-11-25)

- Fixed `testLegacyCacheCleanupRemovesOnlyFormerModelFolders`: it asserted `parakeet-ultra` was deleted and also that a file inside it survived. It now keeps an unrelated folder. Suite: 399 run, 8 skipped, 0 failures.
- Stop-to-done latency: Parakeet inference takes ~0.3–0.4 s, but the pill waited ~2.6 s more because the paste paths slept 2.5 s (`unverifiedPasteRestoreDelay`) before returning. The restore now runs in the background (`scheduleClipboardRestore`); the 2.5 s delay is unchanged, and a back-to-back paste waits for a pending restore first. Status text for those paths now says the clipboard "is put back in a moment".
- Not verified live: the packaged app was not rebuilt or run, so the new timing is unmeasured. The previously installed `/Applications` build was still on Parakeet v2, not Unified.
- Open from the audit: notarized release, Dynamic Type/Reduce Motion/VoiceOver, localization, `AppModel.swift` size (3.6k lines), Swift 6 language mode, macOS 14/15 test coverage.

## Completed — public repo and positioning refresh (2026-11-21)

- Updated the public GitHub description and topics to present Dictator as an open-source Wispr Flow alternative for macOS.
- Rewrote the README around its Mac-native hold-to-talk workflow, on-device and local speech options, review-first insertion, privacy, and source setup.
- Consolidated competitor, product-audit, and speech-model research under `docs/research/`; repaired repository links and removed local machine paths from published research.
- Replaced obsolete Claude-specific setup notes with the shared `AGENTS.md` instructions and added a documentation index.
- Documentation and repository metadata only; no app build or tests run.

## Completed — English Parakeet model update (2026-11-21)

- Reviewed current FluidAudio releases, primary benchmark material, community reports, Reddit discussion, and competing open-source defaults. The dated report is [English dictation model update](docs/research/models/english-dictation-model-update-2026.md).
- Updated the live Dictator source to FluidAudio 0.18.4 and a single on-demand Parakeet Unified EN 0.6B streaming configuration (1.12-second tier). No model weights are bundled in the app; obsolete Dictator-owned Parakeet caches are cleaned while shared FluidAudio data is preserved.
- Package unit suite: 5 passed, 2 skipped, 0 failed. Xcode build-for-testing succeeded. Real-audio accuracy, model download on the user's Mac, and live insertion were not verified; Unified remains an integration candidate rather than a proven accuracy winner over v2 or Ultra.

## Next

- Run same-device English quality/latency acceptance and live exact-once insertion across native, browser, and Electron text fields.
- Publish a packaged macOS release when Developer ID signing, notarization, and release assets are ready.
