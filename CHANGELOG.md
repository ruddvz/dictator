# Changelog

Versions are MAJOR.MINOR.PATCH. The build number in Settings → About is the number of commits, so every build has its own. Change the version with `./Scripts/version.sh`, release it with `./Scripts/release.sh`.

## 2.0.0 Silk (unreleased)

A new look for everything you see, and a voice to match the name.

**New**

- The whole window is one dark stage with silk that moves with your voice, and what you said is written on a single sheet of paper over it.
- Home is a record of what you said, with the time in the margin and your figures beside it.
- Insights draws your year as one voice, a line for every day, with ranks from Soft-spoken to Dictator for Life.
- Style shows one sentence marked up like a proof, so you see what each cleanup level strikes out.
- Transforms and Meeting notes open beside their list, and you edit the text where it stands.
- Vocabulary is set in columns like a dictionary.
- Four dictation bars: Silk, Contour, Dictated line and OG, each in colour or black and white.
- A new logo, app icon and menu bar icon with a shape for every state, and a menu that opens on a card.
- Search in Settings, ⌘F on every page with something to find, and commands for every page.
- Esc after you let go of the key stops the typing. The words are kept on the dictation bar, in case you want them after all.
- Undo for deletes, and an app picker for app profiles.
- Dictate with Whisper, a third engine that runs on your Mac: many languages, automatic language detection, and six model sizes.
- Spoken lists, paragraph breaks in long dictations, and greetings and sign-offs on their own lines in emails.
- Files takes several recordings at once and works through them in order.
- Label speaker turns and rename speakers in meeting notes. Dictator doesn't recognise who is talking.
- A preferred order for microphones, and a choice to lower other audio to 15% while you dictate instead of muting it.
- Writing mode, engine and language in the dictation bar's right-click menu, and "Correct Last Dictation" there and in the menu bar.

**Better**

- Installing from source stops if signing fails, instead of quietly installing a copy macOS no longer trusts.
- The silk is drawn without taking every processor core at once.
- Every page's title stands in the same place and the sheet starts at the same height, so nothing jumps when you change page.
- A result in Settings search opens the section, scrolls to the setting and lights it up.
- Setup doesn't wait for Speech Recognition when you use a downloaded engine, which doesn't need it.
- Names from your vocabulary are matched by sound as well as spelling, so "super base" becomes "Supabase".
- Whispered and quiet speech is raised before Parakeet hears it.
- Consecutive dictations in the same app get a space between them.

**Fixed**

- The card at the top of the menu bar menu shows again on macOS 27 and reaches both edges of the menu, and drop-downs keep their tick beside the chosen item.
- The menu bar menu said "Apple Speech" when Whisper was the engine, and "Mute" when audio was set to be lowered.
- "Open Dictator" in the menu does so even when the app started at login without a window.
- Cancelling a held dictation with Esc offers Undo, like every other cancel.
- Buttons over the bright part of the silk are easier to read.
- Silent Lab no longer draws the trash button over a word's count or cuts off labels, and the setup card stays out of the way in small windows.
- Insights says "a novel's worth", not "1 novels' worth".
- The ribbon in the dictation bar fades out instead of stopping at a hard edge.
- Text contrast in light mode, on every surface.
- Files put an old transcript back each time you opened it, and accepted files that are not recordings.
- Earlier meeting notes couldn't be read while a meeting was being recorded.
- Meeting durations, a flickering clipping hint, cut-off descriptions in Settings, and streaks that named the wrong start day.
- Every build used to call itself 1.0.0. Now each has its own number and commit.

## 1.0.0 (2026-11-25)

The first release: hold fn and talk, on-device recognition with Apple Speech or Parakeet, cleanup levels, tone by app, transforms, files, meeting notes, vocabulary and insights.
