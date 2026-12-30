# Checking 2.0 on a Mac

For the agent (or person) with the Mac. Most of 2.0.0 was built and seen on 2026-12-28 (see `PROGRESS.md`). The changes after that were written where Xcode can't run, so they have not been built, tested or seen. Your job is to find out what is wrong, fix it, and say honestly what you checked.

Read `AGENTS.md` first. Three rules matter most here: install only through the scripts, never run a build from `.build/`, and leave the text insertion code as it is unless it is what's broken.

## 1. Get it and build it

The work is on the branch `cleo/zealous-euler-6sdtez`, in [pull request 6](https://github.com/ruddvz/dictator/pull/6). Use the existing copy in `~/Projects/Dictator`. If `git status` shows changes there, stop and ask before switching. Before installing, make a backup in the old version: Settings → Data & privacy.

```sh
cd ~/Projects/Dictator
git fetch origin && git switch cleo/zealous-euler-6sdtez && git pull --ff-only
./Scripts/version.sh
./Scripts/install.sh --check
./Scripts/test.sh
./Scripts/install.sh
```

- Expect compile errors: the app code was only type checked against stand-ins for Apple's frameworks, and the tests were only parsed. Fix them in small commits on this branch and push.
- `xcodegen generate` may rewrite `Dictator/Info.plist`. If that is the only difference, commit it.
- Settings → About must read "Version 2.0.0 Silk, build N (commit)", with no "+", and the same as `./Scripts/version.sh`.
- Dictation history, words, settings and Accessibility permission from the old version must still be there.

### New since the last check

Look at these first.

1. **Titles.** Go through ⌘1 to ⌘7 and Settings. The title, the line under it and the sheet's top edge must not move by a point, at 980 × 680, 1240 × 860 and full screen. Do the same with a meeting recording and with a file chosen.
2. **Home** has no greeting. "Hold fn and talk." is the title, with the keycap level with the words. Try a long shortcut such as ⌃⌥⇧Space.
3. **Menu bar menu.** The card reaches both edges, also with a long microphone name. It lights up under the pointer, and a click opens the window. Drop-downs show their tick and their current value. The engine shown is the one in Settings.
4. **Login launch.** Quit, start Dictator with no window (as at login), then choose Open Dictator in the menu.
5. **Esc.** While holding: cancelled, with Undo. After letting go, before the text lands: nothing is typed and the words are on the card. Then dictate again: it types as usual, exactly once.
6. **Settings search.** "clipboard", "preferred" and "logs" each scroll to the setting and light it.
7. **Setup tour** with Parakeet chosen: Speech Recognition is marked optional and doesn't block.

## 2. Look at every page

```sh
mkdir -p /tmp/dictator-shots
TEST_RUNNER_DICTATOR_SNAPSHOT_DIR=/tmp/dictator-shots ./Scripts/test.sh
```

This draws every page full and empty at 1240 × 860, and full at 980 × 680, in light and dark, plus every pill state. Compare them with `docs/assets/screens`, which are drawings of the intended design. The silk is a Core Animation layer and may be missing from these pictures; judge it in the running app.

| Page | Look for |
| --- | --- |
| Every page | The title and the sheet's edge stay in one place when you change page. Title and first line start at the same x. Nothing is cut off at 980 × 680. Text over the bright part of the silk is easy to read. |
| Home | The line fits at every width. Figures give way to the words when the window is narrow. The open dictation isn't listed twice. Undo works after a delete. |
| Insights | The day under the pointer is read out. Month names don't collide. A single day of data and no data both look deliberate. |
| Style | The struck-out sentence matches the chosen level. Tone choices are saved. |
| Transforms | The rail scrolls with many of your own transforms. ⌘↩ runs the chosen one. Use this version, then undo. |
| Files | Drop a recording on any part of the page. Drop a picture: it is refused with a reason. A long transcript scrolls smoothly. |
| Meeting notes | Record two minutes with both sides. Read an earlier note while recording. Stop, then edit, copy and export. |
| Vocabulary | Columns are balanced with 3, 30 and 300 words. Import and export. |
| Settings | Search finds "clipboard", "microphone" and "history". Each section fits. All four bar styles, in colour and in black and white. |
| Setup tour | Help → Dictator Setup Tour, all steps. |
| Menu bar | The icon in a light and a dark menu bar, in every state. The card at the top of the menu, and its highlight. |

## 3. Use it

These need a person to hold fn and speak, so ask the owner. Quit other dictation apps first.

1. Dictate into Notes, Mail, Messages, a browser text field, Slack and VS Code. Each text lands **exactly once**, and the clipboard is what it was before.
2. Hands-free, cancel and undo, paste again, undo insertion, edit selected text by voice.
3. A whisper, a minute-long sentence, and silence.
4. A password field: nothing is typed.
5. Watch the pill over a light and a dark window: listening, writing, typed, cancelled, failed.
6. Unplug the microphone while speaking. Turn Accessibility off, then on.
7. Choose WhisperKit in Settings → Dictation, download its default model, and dictate in English and in one other language with Auto-detect.
8. Say "first ... second ... third ..." and a dictation of 60 words or more: a list, then paragraphs.
9. Drop three recordings on Files at once: all three finish, and a failed one can be retried.
10. Record a two-minute meeting, format its speaker turns, and rename Speaker 1.

## 4. Access and speed

- The keyboard alone: Tab, arrows, ⌘F, ⌘↩, ⌘1 to ⌘7, esc. Focus is always visible.
- VoiceOver on Home, Insights and Vocabulary. Every button has a name, and a history row offers its actions.
- Reduce Motion on: nothing drifts, slides or counts up.
- Activity Monitor: near 0 % CPU with Home open and idle, and with the window closed. Note it while dictating.

## 5. Real pictures for the README

```sh
./Scripts/readme-shots.sh
```

It redraws `docs/assets/screens` from the app with sample text. Look at each picture. If the silk is missing, take window captures instead, but only with the owner's agreement and with nothing private in them. The ones in the repository still show the old, taller headers, so commit the new ones.

## 6. Finish

1. Add what you checked, what you fixed and what is still open to the top of `PROGRESS.md`. Say what was seen live and what wasn't. Push.
2. Score each page out of 100 with one reason, and fix anything under 95 that you can.
3. Tell the owner. **They** decide on merging the pull request and on releasing.
4. When they say yes: merge into `main`, put the date in place of "(unreleased)" in `CHANGELOG.md`, and run `./Scripts/release.sh`. It uploads a draft; the owner presses Publish.
