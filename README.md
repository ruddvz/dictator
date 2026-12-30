<div align="center">
  <img src="docs/assets/brand/banner.png" alt="Dictator. Hold fn and talk." width="880">
  <h1>Dictator</h1>
  <p><strong>Hold <kbd>fn</kbd>. Talk. Clean text lands wherever your cursor is.</strong><br>
  Free, open-source dictation for macOS that never sends your voice anywhere.<br>
  <em>The only dictator that takes orders.</em></p>
  <p>
    <a href="https://github.com/ruddvz/dictator/releases/latest"><img alt="Download" src="https://img.shields.io/github/v/release/ruddvz/dictator?style=for-the-badge&label=Download&color=456F5C&labelColor=1B2722"></a>
    <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/License-MIT-D6ECE0?style=for-the-badge&labelColor=1B2722"></a>
    <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-D6ECE0?style=for-the-badge&labelColor=1B2722">
    <a href="https://github.com/ruddvz/dictator/stargazers"><img alt="Stars" src="https://img.shields.io/github/stars/ruddvz/dictator?style=for-the-badge&label=Stars&color=D6ECE0&labelColor=1B2722"></a>
  </p>
  <p><a href="#install">Install</a> · <a href="#a-look-around">A look around</a> · <a href="#how-it-compares">How it compares</a> · <a href="#shortcuts">Shortcuts</a> · <a href="#privacy">Privacy</a> · <a href="#troubleshooting">Help</a> · <a href="CHANGELOG.md">What's new</a></p>
  <img src="docs/assets/dictation.webp" alt="Someone holds fn and says: um, we could, like, meet at four PM, no actually 5 PM. Dictator types: We could meet at 5 PM." width="880">
</div>

You say it the way people talk, with the *um*, the *like* and the change of mind. Dictator types what you meant, in Messages, Slack, your editor, a browser or a terminal.

- **Private by design.** Speech is recognised on your Mac. There is no account, no cloud, no analytics, and no server to trust.
- **Free, all of it.** MIT licensed. No word limits, no subscription, no locked features.
- **Yours to shape.** Your names and spellings, your tone in each app, your own rewrites, and four looks for the bar.
- **More than dictation.** Meetings, recordings and rewrites in the same small app, on the same terms.

If that sounds like the dictation app you wanted, a star helps other people find it.

## A look around

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/screens/home-dark.jpg"><img src="docs/assets/screens/home-light.jpg" alt="Home: Hold fn and talk, with today's dictations and figures"></picture>

**Home** is the record. Everything you said today, where it went, and a search for the rest.

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/screens/insights-dark.jpg"><img src="docs/assets/screens/insights-light.jpg" alt="Insights: 12,480 words, and a year of dictation drawn as a waveform"></picture>

**Insights** draws your year as one voice, a line for every day, and gives you a rank to live up to.

<table>
<tr>
<td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/screens/style-dark.jpg"><img src="docs/assets/screens/style-light.jpg" alt="Style: a sentence with its slips struck out"></picture><br><b>Style.</b> See exactly what cleanup strikes, and set a tone for each kind of app.</td>
<td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/screens/transforms-dark.jpg"><img src="docs/assets/screens/transforms-light.jpg" alt="Transforms: rough dictation beside the polished version"></picture><br><b>Transforms.</b> Polish it, shorten it, or turn it into a list. You see the result before anything changes.</td>
</tr>
<tr>
<td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/screens/files-dark.jpg"><img src="docs/assets/screens/files-light.jpg" alt="Files: drop a recording"></picture><br><b>Files.</b> Drop one recording or a whole batch, get text, SRT or WebVTT.</td>
<td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/screens/meetings-dark.jpg"><img src="docs/assets/screens/meetings-light.jpg" alt="Meeting notes: a recording in progress beside earlier minutes"></picture><br><b>Meeting notes.</b> Your microphone, the Mac's audio, or both. A summary and action items, and no bot in the call.</td>
</tr>
<tr>
<td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/screens/vocabulary-dark.jpg"><img src="docs/assets/screens/vocabulary-light.jpg" alt="Vocabulary: names and terms in dictionary columns"></picture><br><b>Vocabulary.</b> Names, snippets and corrections. You have the final word.</td>
<td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/screens/pill-styles-dark.jpg"><img src="docs/assets/screens/pill-styles-light.jpg" alt="Settings: four styles for the dictation bar"></picture><br><b>Four bars.</b> Silk, Contour, Dictated line and OG, in colour or black and white.</td>
</tr>
</table>

<sub>The pictures of the app are drawn by the app itself, with sample text. The animation at the top is an illustration.</sub>

## How it compares

As of December 2026. The other two are good apps; pick the one that fits.

| | Dictator | [TypeWhisper](https://github.com/TypeWhisper/typewhisper-mac) | [Wispr Flow](https://wisprflow.ai) |
|---|---|---|---|
| **Your voice is processed** | On your Mac, always | On your Mac, or in a cloud you set up | [In the cloud](https://docs.wisprflow.ai/privacy/overview) |
| **Works offline** | Yes, once its model is downloaded | Yes, with a local engine | [No](https://wisprflow.ai/security) |
| **Account** | None | Not needed; optional for Premium | Needed |
| **Cost** | Free, every feature | Free, with paid Premium features | [Free plan with a weekly word limit, or a subscription](https://wisprflow.ai/pricing) |
| **Source** | MIT | GPL v3 | Closed |
| **Meetings** | Built in, no bot, stays on your Mac | Recorder; calendar automation is Premium | Notetaker, in the cloud |
| **Speech engines** | Parakeet, Whisper and Apple Speech, all on your Mac | Many, local and cloud | Its own |
| **For developers** | The source | Plugins, command line, local HTTP API | [MCP server](https://docs.wisprflow.ai/articles/9551372685-connect-an-mcp-client-to-wispr-flow-remote-mcp-server), API on request |
| **Install** | DMG (not notarized yet), or one script | DMG or Homebrew | DMG |

**Choose Dictator** if you want one calm app that keeps everything on your Mac and costs nothing. **Choose TypeWhisper** if you want plugins, automation or a cloud engine. **Choose Wispr Flow** if you also dictate on a phone or on Windows and don't mind the cloud.

## Install

Dictator needs **macOS 14 or later** (Apple silicon or Intel). There is no notarized release yet, so pick one of two routes.

| | Download the DMG | Build from source |
|---|---|---|
| **Best for** | Trying it in a minute | Daily use |
| **Needs** | Nothing | Full Xcode, plus Homebrew if XcodeGen is missing |
| **First open** | macOS blocks it once; you allow it (steps below) | Opens normally |
| **Updates** | Download the new DMG; re-allow it; you may need to switch Accessibility off and on | `git pull && ./Scripts/install.sh`; permissions persist |

### Option A: download

1. Get `Dictator-<version>.dmg` from the [latest release](https://github.com/ruddvz/dictator/releases/latest) and drag **Dictator** onto **Applications**.
2. Open it. macOS says it can't verify the app, because it isn't notarized. Click **Done**, open **System Settings → Privacy & Security**, scroll down, click **Open Anyway** next to Dictator, and confirm. You do this once per downloaded version.
   Terminal alternative: `xattr -dr com.apple.quarantine /Applications/Dictator.app`

### Option B: build from source (recommended)

```sh
git clone https://github.com/ruddvz/dictator.git
cd dictator
./Scripts/install.sh
```

The installer checks your Mac, installs XcodeGen if needed, creates a stable local signing identity, builds the app, copies it to `/Applications`, and opens it. The first build takes several minutes. Run `./Scripts/install.sh --check` to test prerequisites without building. If macOS asks whether `codesign` may use "Dictator Local Signing", choose **Always Allow**.

Because the app is signed with *your* local identity, macOS keeps its Accessibility permission across updates. Do not run raw builds from `.build/`; always install through the script.

### First launch

1. Allow **Microphone** and **Speech Recognition** when macOS asks.
2. Switch Dictator on under **System Settings → Privacy & Security → Accessibility**. This is what lets **fn** start dictation and lets Dictator type into other apps.
3. For better accuracy, open **Settings → Dictation** and choose **Parakeet** for English or **WhisperKit** for other languages and mixed accents. The model downloads once (about 600 MB for either default) and then works offline.

## Using Dictator

- **Dictate:** focus a text field, hold **fn**, speak, release. The text is typed into the field. Password fields are always skipped.
- **Hands-free:** double-press **fn**, talk as long as you like, press **fn** once to stop.
- **Review first:** turn off **Settings → Typing → Type into the focused field**, or start from **Home**. Edit the transcript, then **Copy** it and paste with **⌘V**.
- **Cancel:** press **esc** while dictating. **Undo insertion** (⌥⇧U) restores the field's original contents.
- **Edit by voice:** select text anywhere, hold **⌥⇧E**, and say the change ("make this shorter").

When a web or Electron app (Chrome, Slack, VS Code, Codex) doesn't accept direct insertion, Dictator falls back to pasting with ⌘V and then restores your clipboard.

## Features

- **Three speech engines, all on your Mac.** Pick one in Settings → Dictation, or right-click the bar.
  - *Apple Speech* needs no download, and words appear as you speak.
  - *Parakeet* is a fast, accurate model for English. Text arrives when you let go.
  - *Whisper*, through WhisperKit, handles many languages, can detect which one you are speaking, and comes in six sizes from Tiny to Large v3.
- **Structure as you speak.** Say "bullet point" or "first, second, third" to get a list. Long dictations break into paragraphs, and emails get their greeting and sign-off on their own lines. Code is left alone.
- **Second opinions.** If the latest dictation came out wrong, run it through another engine from Home without saying it again.
- **Your vocabulary.** Add names and spellings, correction rules and reusable snippets. Your engine prefers your words when the audio is close, near misses such as "super base" become "Supabase", and a built-in list covers common tech names.
- **Cleanup levels.** *Raw* keeps every word, *Clean* removes um/uh/stutters and false starts, *Polished* also uses an on-device model for punctuation and fillers.
- **Tone per context.** Set formal, casual or very casual styles for personal messages, work messages, email and other apps. Code is never restyled.
- **Per-app profiles.** Dictator adapts its mode and vocabulary to the app you are typing into.
- **Transforms.** Polish, make concise, professional tone, bullet points, action items, remove fillers, or write your own. Apple Intelligence options need macOS 26 or later and an available on-device model.
- **Files.** Turn audio or video into text on this Mac with Parakeet, Apple Speech or a downloaded WhisperKit model. Add several and they are worked through in order, with retry for any that fail. Export text, SRT or WebVTT (subtitle timing needs Apple Speech or WhisperKit).
- **Meeting notes.** Transcribe your microphone, Mac audio, or both as a meeting happens; get a local summary and action items. Source audio is not saved. System-audio capture needs macOS 14.2 or later. You can label speaker turns and rename speakers afterwards; Dictator doesn't recognise who is talking.
- **Microphones and sound.** List your microphones in order and Dictator uses the first one connected. While you talk, it can mute your Mac's audio or lower it to 15%, then put it back.
- **Search and undo.** ⌘F searches your dictations, transcripts, meetings, words and settings. Delete something by mistake and you can take it back; deletes that can't be undone ask first.
- **Four dictation bars.** Pick one in Settings → Appearance, or right-click the bar.
- **Silent Lab.** An experimental area for capturing mouthed words.

## Shortcuts

The dictation, editing and insertion keys can be changed in **Settings → Shortcuts**. The ⌘ keys work while Dictator is in front.

| Action | Default |
|---|---|
| Dictate (hold) | **fn** |
| Hands-free | **fn fn** |
| Paste last dictation | **⌃⌘V** |
| Cancel dictation | **esc** |
| Edit selected text by voice | **⌥⇧E** |
| Paste again (re-type the latest output) | **⌥⇧I** |
| Undo insertion | **⌥⇧U** |
| Silent capture | **⌥⇧M** |
| Hide or show the sidebar | **⌃⌘S** |
| Go to a page, Home to Vocabulary | **⌘1** to **⌘7** |
| Transcribe a file | **⌘O** |
| Search the page | **⌘F** |
| Run a transform, or transcribe the chosen file | **⌘↩** |
| All shortcuts | **⌘/** |
| Settings | **⌘,** |

## Privacy

- **Speech stays on your Mac.** Apple Speech uses on-device recognition. If macOS can't recognize your language on-device, Dictator stops and says so; it never sends audio to a remote recognizer.
- **Local models only.** Parakeet, WhisperKit and the Polished cleanup model are downloaded once when you choose them, then run offline. Those model downloads are the only network use, and there is no analytics or tracking code.
- **Audio isn't kept.** Dictation audio stays in memory. The latest one is held there so you can transcribe it again, until the next one replaces it. Meeting and file transcripts are saved on your Mac as text.
- **History is yours.** Turn it off, set an expiry, or delete it in **Settings → Data & privacy**. You can export and back up your personal data; see the [personal data and backup guide](docs/PERSONAL_DATA_BACKUP.md).
- **No account, no cloud, no analytics.**

## Troubleshooting

| Problem | Fix |
|---|---|
| **fn does nothing** | Switch Dictator on under Privacy & Security → Accessibility. If it's already on, switch it off and on again (needed after updating a DMG build). Check that System Settings → Keyboard doesn't map the Globe key to the emoji picker or another action. |
| **macOS says the app can't be opened** | The DMG isn't notarized. Use **Open Anyway** in Privacy & Security, or install from source. |
| **Text doesn't appear in an app** | Turn on **Settings → Typing → Paste fallback**, or use Review first and paste with ⌘V. |
| **Words are misheard** | Choose Parakeet or WhisperKit in Settings → Dictation, then add the word under **Vocabulary**. |
| **The first Parakeet use is slow** | The model downloads and prepares once (about 600 MB). |
| **Build fails** | Run `./Scripts/install.sh --check`. You need full Xcode (not just the Command Line Tools), opened once to accept the license. |

## Known limits

- Version 2.0 is a full redesign. Which build you have is in Settings → About; please include it when you report something.
- Not notarized yet; a one-click install needs an Apple Developer ID.
- Parakeet is English-only. Only Whisper can detect the language; with Apple Speech you choose it.
- Meeting notes don't identify speakers. "Format speaker turns" labels paragraphs in turn as Speaker 1 and Speaker 2, for you to correct.
- Direct insertion has not been verified in every app. If a field misbehaves, please [open an issue](https://github.com/ruddvz/dictator/issues) with the app name and macOS version.

## Contributing

Issues and pull requests are welcome.

```sh
./Scripts/test.sh
```

Tests run locally; the GitHub workflow is manual-only.

Work on `main` with small, focused commits, and record what you finished in [PROGRESS.md](PROGRESS.md). Agents and contributors should read [AGENTS.md](AGENTS.md) first: it explains the signing rule above and the text-insertion rules that must not be reverted. The [documentation index](docs/README.md) covers design, testing and research.

**Versions.** Dictator uses MAJOR.MINOR.PATCH, listed in the [changelog](CHANGELOG.md). `./Scripts/version.sh` shows or changes the version, `./Scripts/release.sh` tests, builds the disk image, tags it and uploads a draft release, and `./Scripts/readme-shots.sh` redraws the pictures above from the real app.

## License and credits

Dictator is [MIT-licensed](LICENSE). Speech models and libraries (FluidAudio, WhisperKit and others) carry their own licenses; see [NOTICE.md](NOTICE.md).
