# Dictator design system

_Silk (2026-12-27), on the Fog & sage palette. Source of truth: `Dictator/Views/Theme/Theme.swift`, `Dictator/Views/Hub/HubFrame.swift`, and `Stage.swift`, `SilkPattern.swift` and `Components.swift` in `Dictator/Views/Components`._

The codes follow the dimensional-drawing convention (S spacing, R radius, H/I sizes, W width) so a spec sheet of any component can reference them directly. Values are points.

## The idea

**Your voice lives on a dark stage. Your words are written on one sheet of paper.**

- **Stage:** the window itself. Green dark, lit from the top right, with one silk running across the whole top, sidebar included. It answers your voice on every page.
- **Band:** the top of the window, where what you do stands on the stage: the page's title, one line under it, and its actions. The same height on every page.
- **Sheet:** a single sheet of paper laid over the rest, where what you said is written. It belongs to the window, not to a page, so its edge stays put and only the words on it change.
- **Written, not boxed:** words on the sheet are separated by space and hairlines. Lists, figures and settings are flat rows. A card is only for something you pick up or pick from: a pill style, a sheet's own controls, an empty state's tile.
- **Silk:** threads that fold over one another. It drifts at rest, opens and lights with your voice, and carries a running light while Dictator works.

### The bands

Every page has the same band, so the title and the sheet's edge never move when you change page. `HubBand.height(for:)` returns `band` (176) for all of them. Only the Silent Lab differs: its titles are on paper, so its sheet starts under the toolbar.

| Token | Value | Use |
| --- | --- | --- |
| `band` | 176 | window top to sheet |
| `stageTitle` | 60 | the title's line, whatever is written in it |
| `stageSubtitle` | 18 | the one line under it |
| `bandFoot` | 30 | that line to the sheet's edge |

Nothing goes above the title: no greeting, no eyebrow, no status line. If a page needs more room, it uses the sheet.

A page is `HubPage(.style) { header on the stage } content: { words on the sheet }`. The header is always `StageHeader`: a title, one line under it, actions at the right. The title can be more than words: Home sets the key into its line, Insights counts the words up, Meeting notes runs the clock. An alert may take a second line, which runs into the foot. The content is `SheetScroll`, or a rail (`railWidth` 270) and a `SheetScroll` with a `ColumnRule` between them and `fillsWidth: true`. The first run uses the same frame, small.

**Narrow windows.** `\.hubWindow` is the window's size. Under `narrowWindow` (1140) Home's figures give their column to the words (Insights still has them), Insights' four figures become two by two, and lines that only repeat something give way. The smallest window is 980 × 680, and every page must be complete in it.

## Why this exists

A survey of the views before the redesign found 18 distinct padding values, 18 stack gaps, 7 corner radii, 77 caption-size labels, and three page widths. Everything new uses the tokens below; when a value isn't in a table, it doesn't belong in the UI.

## Spacing

A 4-pt grid. Views use the role tokens below the steps, so a page can't pick its own gap.

| Code | Token | Value | Use |
| --- | --- | --- | --- |
| S0 | `Theme.s0` | 2 | hairline-thin nudges: row label ↔ detail, icon-button clusters |
| S1 | `Theme.s1` | 4 | icon ↔ label in tight chips, small offsets |
| S2 | `Theme.s2` | 8 | control gaps |
| S3 | `Theme.s3` | 12 | section title → content, items in a stack, chip padding |
| S4 | `Theme.s4` | 16 | card padding, row padding, grid gutter |
| S5 | `Theme.s5` | 24 | between sections on a page, roomy card padding |
| S6 | `Theme.s6` | 32 | page header → first section, page bottom margin |
| S7 | `Theme.s7` | 48 | large gaps, feature tiles |
| S8 | `Theme.s8` | 64 | large plots and label columns |

| Role token | Value | Use |
| --- | --- | --- |
| `pageGutter` | 40 | the words' inset from the sheet's sides, on the stage and on the sheet |
| `sheetTop` / `bandFoot` | 34 / 30 | sheet top → its first line; the band's words ↔ the sheet's edge |
| `pageTop` / `pageBottom` | 40 / S6 | the Silent Lab, whose titles are still on paper |
| `stagePadding` | 36 | words on a stage panel ↔ its edge |
| `shadowRoom` | S3 | space a scroll view leaves its cards' shadows (`shadowRoomInside` / `shadowRoomOutside`) |
| `headerGap` | S6 | page header → first section (owned by `PageHeader`) |
| `sectionGap` | S5 | between sections (owned by `PageColumn`) |
| `sectionTitleGap` | S3 | section title → its content (`PageSection`, `SettingsGroup`) |
| `titleGap` | S2 | title → subtitle in `PageHeader` and `LabHero` |
| `stackGap` | S3 | items inside a card or section |
| `gridGap` | S4 | gutter between cards in a `CardGrid`, both ways |
| `cardPadding` / `cardPaddingL` | S4 / S5 | inside a card / roomy cards (insights, banners, sheets) |
| `rowPaddingV` / `rowPaddingH` | S4 / S4 | settings, group and list rows |
| `controlGap` / `iconGap` | S2 / S2 | buttons in a row / glyph ↔ label |
| `figureGap` | 6 | figure ↔ its unit label |
| `leading` | 3 | extra line spacing for reading text and transcripts |

## Radius

| Code | Token | Value | Use |
| --- | --- | --- | --- |
| R0 | `Theme.sheetRadius` | 20 | the sheet's two top corners |
| R1 | `Theme.r1` | 18 | stage panels, the drop zone |
| R2 | `Theme.r2` | 14 | cards, lists, option cards |
| R3 | `Theme.r3` | 8 | rows inside cards, sidebar rows, icon buttons, bars |
| R4 | `Theme.r4` | 4 | small marks and pill key caps |
| RC | `Theme.controlRadius` | 10 | buttons, menus, fields, sidebar rows |
| RS | `Theme.stageControlRadius` | 12 | the button on a stage |
| | `Capsule` | h ÷ 2 | chips, pill, step strip |

Nested corners are concentric: `Theme.inner(outer, padding:)` gives `outer − padding`, never under R4. Cards (R2) sit at least S4 inside the sheet (R1), so their corners never pinch.

## Strokes

| Token | Value | Use |
| --- | --- | --- |
| `hairlineWidth` | 1 | borders, dividers (`RowDivider`, `ColumnRule`) |
| `selectedStroke` | 1.5 | selected cards, focused fields, drop zone |
| `ruleWidth` | 2 | tab underline, quote rule, accent bars |
| `dash` | [6, 4] | suggestion chips |

## Size

| Code | Token | Value | Use |
| --- | --- | --- | --- |
| H0 | `Theme.stageButton` | 40 | the one button on a stage |
| H1 | `Theme.controlHeight` | 36 | buttons, menus, form fields (macOS large) |
| H2 | `Theme.fieldHeight` | 32 | inline search fields, `IconButtonStyle`, step strip |
| H3 | `Theme.toolbarButton` | 28 | toolbar icon controls |
| H4 | `Theme.chipHeight` | 24 | chips, compact menus, category bars |
| H5 | `Theme.sidebarRow` | 36 | sidebar and settings-nav rows, 4 pt apart |
| H6 | `Theme.listRow` | 52 | minimum list row |
| H7 | `Theme.rowMinHeight` | 64 | settings row: label + description + control |
| H8 | `Theme.optionCardHeight` | 136 | `SelectableCard` minimum |
| | `editorShort` / `editorTall` | 72 / 220 | inline editors' minimum heights |
| | `editorShortMax` | 120 | where an instruction field stops growing |
| | `progressHeight` / `dot` / `shareBar` | 4 / 8 / 20 | thin progress tracks / status dots / the bar that splits your words by app |
| | `silkHeight` / `yearHeight` / `cursorBar` | 330 / 176 / 3 × 20 | the silk across the window / the year as one voice / the cursor beside where you are |
| | `onboardingSize` / `onboardingStageHeight` | 640 × 664 / 196 | the setup tour and the stage it opens with |
| | `headline` | 78 | Home's line; it steps down to fit |
| | `washHeight` | 260 | the silk behind a Silent Lab title |
| I1 | `Theme.iconXS` | 12 | chevrons, tiny checks |
| I2 | `Theme.iconS` | 14 | chips, meta lines, arrows |
| I3 | `Theme.iconM` | 16 | buttons, inline glyphs, the selected check |
| I4 | `Theme.iconL` | 18 | sidebar, nav, option cards, notices |
| I5 | `Theme.iconXL` | 28 | empty states, feature glyphs |
| | `Theme.brandMark` | 22 | the mark beside the wordmark, in an `iconXL` slot |
| | `iconColumn` / `iconTile` | 20 / 32 | fixed glyph slot so labels line up / notice tile, a history row's app icon |
| W | `Theme.pageWidth` | 1040 | shared page column maximum, with 40 pt gutters (see `pageLayout`) |
| WH | `Theme.homeWidth` | 1160 | every hub page; wider windows leave the space at the right, so words never move sideways |
| WC | `Theme.railWidth` / `recordColumn` / `timeMargin` | 270 / 190 / 62 | a list down the sheet's left side / Home's figures / times hung in the margin |
| | `sideColumn` | 280 | the Lab's side card |
| WS | `Theme.sidebarWidth` | 216 | fixed sidebar (68 collapsed) |
| WN | `Theme.settingsNavWidth` | 160 | settings section list |
| WM | `Theme.menuWidth` / `menuWidthCompact` | 196 / 160 | menus in settings rows / menus sharing a line |
| WB | `Theme.buttonMinWidth` | 96 | trailing buttons in a settings column |
| WD | `Theme.detailWidth` | 440 | settings-row label + detail column |
| WR | `Theme.readingWidth` | 560 | subtitles and paragraphs |
| WE | `Theme.noteWidth` | 384 | centred empty-state messages |
| WT | `Theme.sheetWidth` / `sheetWidthWide` | 520 / 620 | editor sheets / grid sheets (languages) |
| WP | `Theme.popoverWidth` | 320 | toolbar popovers |
| | `searchWidth` / `timeColumn` / `valueWidth` / `meterWidth` | 180 / 80 / 48 / 120 | search text, the time beside a cancelled dictation, numeric readouts, level meters |

The stage's words and the sheet's words share one 1160 column, so a page title and the first line under it start at the same x. Pages with a rail pass `fillsWidth: true` and start at the sheet's edge instead.

## Color

Each color has a light and dark value (`Theme.dynamic`). Light is the default; Settings › Appearance offers System / Light / Dark.

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| `paper` | #EBEFEC | #0F1311 | under the Silent Lab and popovers |
| `windowHigh` / `windowMid` / `windowLow` / `windowDeep` | #33574A / #1F322A / #131C18 / #0E1512 | #27463A / #16241E / #0C1210 / #090E0C | the window's light, from the top right outward (`StageLight`) |
| `sheetEdge` / `sheetShadow` | white at 55 % / #040A07 at 55 % | #E9EEEB at 13 % / same | the sheet's lit top edge / its shadow up onto the stage |
| `sheet` | #F8FAF8 | #171C1A | the sheet |
| `card` | #FFFFFF | #1F2523 | lifted off the page: lists, groups, controls, fields |
| `well` | #F2F4F2 | #252C29 | pressed into a card or the page |
| `liftNear` / `liftFar` | #18201C at 5 / 8 % | black at 25 / 32 % | a card's two shadows (`LiftedShape`) |
| `cardEdge` / `cardEdgeLit` | #18201C at 9 / 5 % | #E9EEEB at 6 / 13 % | a card's edge, bottom / top |
| `selection` | #E0E7E2 | #26302B | selected row in the Silent Lab |
| `hover` | #E7ECE8 | #1E2522 | hover fills |
| `hairline` | #DCE1DD | #2C3430 | borders, dividers |
| `ink` / `ink2` / `ink3` | #1E2321 / #525B56 / #656E69 | #E9EEEB / #A9B4AE / #8B9690 | primary / secondary / tertiary text. Every text colour, including `signal` and the state colours, is at least 4.5:1 on `paper`, `sheet`, `card` and `well` in both modes (`ThemeContrastTests`) |
| `signal` | #456F5C | #7FB39C | the one accent: primary buttons, live mic, progress |
| `signalSoft` | #E3ECE7 | #22322B | tinted fills (active capture, selected cards) |
| `stageHigh` / `stageMid` / `stageLow` | #2C4338 / #1B2722 / #121916 | same | a stage's light, from its brightest point outward |
| `stageInk` / `stageInk2` / `stageAlert` | #F1F4F2 / #B9C7C0 / #F1B5AD | same | text on the stage, at least 4.5:1 on its brightest point |
| `stageHover` / `stageCursor` | `stageInk` at 7 % / #E9F6EF | same | a sidebar row under the pointer / the lit cursor |
| `stageGhost` / `stageGhostHover` / `stageGhostEdge` | `stageLow` at 46 / 30 %, `stageInk` at 22 % | same | the second button and fields on the stage: smoked glass, so words read over the brightest silk |
| `creamHigh` / `creamLow` / `creamInk` / `creamEdge` | #FBFDFB / #E1EAE5 / #1B2722 / #8FAA9C | same | the button and the raised keys on a stage |
| `pillFill` / `pillEdge` | `stageMid` → `stageLow` / `stageInk` 24 % → 9 % | same | the pill's hints and cards: a piece of the stage over other apps |
| `pillHigh` / `pillLow` | #24362E / #101714 | same | the pill's own body, a shade livelier than its cards |
| `monoHigh` / `monoLow` / `monoGlow` / `monoInk` | #1C1C1C / #050505 / #9A9A9A / #FFFFFF | same | the black and white pill, in every style |
| `monoKey` / `monoKeyEdge` | #333333 / #5C5C5C | same | keys in its hints |
| `ogFill` | #121614 | same | OG's body and cards |
| `silkPale` | #D6ECE0 | same | the brightest silk threads |
| `washGlow` | #7FB39C at 26 % | at 14 % | the light behind a page title |
| `heroBase` | #18201C | #0E1311 | the floating pill |
| `heroGlow` | #7FB39C | #7FB39C | sage lit for a dark surface: silk threads, a stage's status dot, the voice's bloom |
| `heroMist` | #8FA7B4 | #7F97A4 | fog-coloured silk threads only; never an accent |
| `keycap` / `keycapEdge` | #DDE7E1 / #9DB5A8 | #2A3A33 / #4C6A5C | shortcut keys |
| `finishing` | #546C7B | #9AB2C0 | slate: transcribing |
| `success` / `danger` | #3B7456 / #A64840 | #8CC4A5 / #E0877E | done / errors and conflicts |

The pill panel is forced dark, so the pill and its card use the dark values of `paper`, `ink`, `ink2`, `hairline`, `well` and `signal`, with no colours of their own. The system accent color is not used. Sage is the only accent; red appears only for errors.

## Type

New York (`Font.display`, the system serif) at a regular weight for titles and figures; SF Pro for everything else. Views never call `.system(size:)` or `.display(_:)` directly, except Home's headline, which steps down from `Theme.headline` to fit. Large serif sizes are set slightly tight (about -2.4 % of the size).

| Token | Face / size / weight | Use |
| --- | --- | --- |
| `hkPageTitle` | serif 50 (`headline`) | every page title: Home's line, the word count and the meeting clock too |
| `hkDocTitle` | serif 46 | a meeting's title, a dictionary letter |
| `hkFigureXL` | serif 44 | a figure in a row of figures |
| `hkProof` | serif 42 | the sentence Style marks up |
| `hkStageTitle` | serif 38 | the nameplate in About |
| `hkTitle1` | serif 30 | onboarding steps, the word being trained |
| `hkFigureM` | serif 28 | stat figures beside a label |
| `hkSheetTitle` | serif 26 | sheet titles, hero metrics |
| `hkFigureStrip` | serif 34 | the figures beside Home's record |
| `hkDisplayBand` | serif 24 | section titles (`SectionTitle`), banner titles |
| `hkTitle2` | serif 22 | card titles, large values |
| `hkReading` | serif 22 | a summary, a rewritten sentence |
| `hkRecord` | serif 20 | what you said, wherever it is on the record |
| `hkCardTitle` | serif 20 | option cards, empty states, the wordmark (medium) |
| `hkDisplayS` | serif 18 | small serif values |
| `hkQuote` | serif 16 | quoted samples |
| `hkTitle3` | 18 semibold | titles inside a card |
| `hkHeadline` | 16 semibold | emphasised row titles |
| `hkRowTitle` | 16 medium | settings and list row labels |
| `hkBody` | 16 | reading text, list rows, editors |
| `hkCallout` | 15 | row descriptions, subtitles |
| `hkControl` | 15 medium | buttons, menus |
| `hkNav` | 15 | sidebar and settings nav (medium when selected) |
| `hkSubhead` | 14 | time column, notice titles, step strip |
| `hkCaption` | 13 | status lines, card descriptions |
| `hkMeta` | 12 | timestamps, counts |
| `hkBadge` | 11 semibold | step numbers |

- Descriptions are one line, two at most. If a control needs a paragraph, the control is wrong.

## Motion

| Token | Spring | Use |
| --- | --- | --- |
| `Theme.snappy` | response 0.32, damping 0.82 | presses, hover, page switch, button state |
| `Theme.gentle` | response 0.5, damping 0.86 | content appearing, numbers, checklist |
| `Theme.glide` | timing curve (0.05, 0.6, 0.4, 0.95), 0.28 s | panels, sidebar width |
| `Theme.fade` | ease-out 0.12 s | colour and opacity only: hover fills, focus rings, drop targets |
| `Theme.calm` | ease-in-out 0.15 s | what `snappy`, `gentle` and `glide` become with Reduce Motion |
| `Motion.exit` | ease-out 0.1 s | outgoing page or settings section, so old and new never overlap |
| `Motion.confirmHold` | 1.4 s | how long "Copied" or a check stays before it settles back |
| `Theme.pressScale` | 0.97 | pressed buttons (icon buttons 0.9, rows and cards 0.98); 1 with Reduce Motion via `Theme.pressed` |

**Rules.** Most motion takes 150–350 ms; springs for things that move, `fade` for things that only change colour. Never put a per-frame clock (`TimelineView(.animation)`, a `Canvas` redrawn every frame) in a page at rest. Use Core Animation (`SilkView`) or nothing. A clock may run only while something is live (dictating, a meeting, a download), and must pause when the window is hidden. Motion never waits on or delays dictation or insertion. **Reduce Motion:** the three springs check the system setting themselves, so `withAnimation(Theme.snappy)` is already safe; anything with its own `.spring(...)`, offset, scale or keyframes must check `accessibilityReduceMotion` and fall back to opacity or nothing.

- **Page switch:** fade + 8 pt rise on insert, fade on removal.
- **Breath ribbon (`BreathRibbon`):** Dictator's voice form, used instead of level bars because Dictator also hears whispers and mouthed speech. One filled ribbon, tapered at both ends: at rest a thin line (half-thickness 0.14) that breathes once every 5 s (`restLoop`); with speech it swells by speech^0.45 (a whisper at energy 0.06 already doubles it), shaped by three slow travelling lobes and a faint halo, and its spine undulates a little. Rises 24/s, falls 6/s. Waiting and working send a bead of breath along the line (0.35 and 0.8 traversals a second). Reduce Motion stops travel; the voice still swells it, and waiting/working fade in place. Used in the toolbar and onboarding. The pill draws the voice as silk instead (`PillStage`).
- **Silk (`SilkView`, `Stage.swift`; the drawing itself is `SilkPattern.swift`):** two or three bands of fine threads. Each band is drawn once per size, off the main thread, into its own layer, so an open page costs the app nothing. **At rest** each band wanders a few points and leans in and out over 19 to 50 s, at its own pace, so the threads shimmer where they cross. **Your voice** (`energy`, the mic level to the power 0.6) opens the drawing by up to 34 %, brightens it and casts a sage bloom, following in 0.16 s. **Waiting and working** dim the threads to half and run a light along them every 1.9 s. Everything holds still while the page scrolls, while the window is hidden, and with Reduce Motion; then the voice only changes the light, and working is a steady glow. Patterns: `.window` runs across the hub and keeps its left side quiet for the words, `.home` does the same on small panels, `.page` fades down into paper for the Lab.
- **Live level on a stage:** put `SilkView` inside `LiveLevel` (or `MeetingLevel`) inside an `IsolatedHost`, so only the silk follows the microphone.
- **Other motion pieces (`Motion.swift`):** `CountingNumber` (counts up once, then rolls), `Nudge` / `.nudge(on:)` (one ±5 pt sideways shake of about 0.37 s, for the pill's error card; none with Reduce Motion), `waveIn` (staggered entrances).
- **Confirmations:** `CopyButton` swaps its glyph and title to a check and "Copied" for `confirmHold`, keeps the wider width, and announces "Copied" to VoiceOver.
- **Files drop zone:** while a file is held over the stage the silk rises, the outline turns solid sage and the title reads "Let go to add it.".
- **Settings sections:** the new section fades in from 6 pt below, and the old one leaves in `Motion.exit`.
- **State icon (`StateIcon`):** the idle Dictator mark and native waveform, hourglass and check symbols for listening, working and completion. The compact listening waveform responds to mic level; it does not animate the surrounding page or rebuild a custom path.
- **Speech envelope (`SpeechEnvelope`):** the ribbon and the morph icon both measure speech the same way: level above a room-noise floor that falls at once and rises 0.02 per second, gate 0.06, span 0.4. Silence stays calm; a long sentence keeps moving.
- **Pill (`FloatingPill.swift`, `PillStage.swift`):** a small stage with the logo alive on it. A text cursor stands at the left; three folds of silk leave it, fill the capsule and run off its far edge. History and reasons: `docs/PILL_UX_ANALYSIS.md`.
  - **One view for every state.** `PillStage` is the pill's body behind its controls. The cursor slides and the silk carries on as the capsule changes size; nothing is swapped mid-dictation, and the silk's clock pauses at rest instead of jumping.
  - **At rest:** 52 × 16, 72 % solid, drawn once with no clock. **Pointer over it:** 84 × 36, the silk starts to flow, with the meeting button beside it. **Listening:** 152 × 36 with a quiet × and a cream ✓, or 104 wide with no controls while the key is held. The silk opens by speech^0.45, so a whisper shows; it bends toward the edges and never touches them. The voice also lights the capsule from below, its rim, and a few points around it. **Opening the microphone:** the cursor blinks and light runs away from it. **Writing:** light runs back into the cursor, which beats as it lands. **Typed:** the silk is gone, a wash of sage is left, and the tick stands exactly where the cursor stood ("Typed into [icon] Notes").
  - **Meeting:** the meeting glyph, silk that gathers to a point before the clock, and a cream ■.
  - **Reduce Motion:** nothing travels, blinks or beats; the voice still opens the silk.
  - **Around it:** the timer joins after 30 s. Hovering a control shows a `PillHint` at once ("Cancel · esc"). Right-click opens the microphone, sounds and hide menu. Drag slides the pill along the bottom edge. Cancel offers Undo for 5 s. Errors stay until handled.
  - **Four styles (`PillStyle`), one behaviour.** Chosen in Settings › Appearance or from the pill's right-click menu; buttons, hints and timing are the same in all of them. **Silk** is the default, described above. **Contour:** the capsule's long sides swell in one smooth curve that leans from side to side, and its ends stay calm so the buttons keep their margin. **Dictated line:** the last words heard, in the serif, ending at the cursor (260 pt wide, 214 while the key is held). It opens with the first word. It looks like Silk until then, during a meeting, or if Speech Recognition isn't allowed, because the live words come from Apple Speech even when Parakeet writes the final text. **OG:** the first pill, kept as it was: 28 pt high, flat `ogFill`, the `BreathRibbon` between a grey × and a sage ✓, a sage line at rest. Its sizes are `PillSizes.og`; leave them alone.
  - **Black and white** is a switch beside the styles, and works with every one. White takes the place of sage and cream, nothing glows, and the app icon in "Typed into" loses its colour. Errors stay red.
  - **Colours come from `PillPalette`** (`\.pillPalette`), never from `Theme.signal` or `pillFill` directly, so a style reaches every hint and card.
  - **Transcript card:** only when there is no text box to type into, or typing failed.
- **Logo:** a D made of a text cursor and a voice. The stem is the cursor, where the words land; the bowl is a band of silk leaving it. Never redraw it by hand, tilt it, or put it in a circle.
  - **One source:** `Scripts/brand/mark.mjs` holds the geometry and `Scripts/brand/build.mjs` makes every file from it: the app icon, `docs/assets/brand` and the disk image background. The results are committed, so packaging draws nothing. `MarkGeometry` (`DictatorMark.swift`) repeats the numbers for the app, and `DictatorMarkTests` pins the two together.
  - **In the app:** `DictatorMark(height:live:cursor:voice:)`, cursor in `ink`, voice in `signal`; on a stage `creamHigh` and `heroGlow`. The bowl fills towards the cursor while Dictator listens.
  - **App icon:** the silk mark on the stage. At 64 px and under a larger, flat mark, because threads that small only blur.
  - **Menu bar:** `MenuBarIcon` draws the mark from `MarkGeometry` as a one-colour template on 18 pt. Colour can't be used there, so every state has its own shape: the voice swells in five steps while listening, is faint while writing, has a record dot inside in a meeting, the whole mark is faint when paused, and the cursor becomes an exclamation mark when the key needs a fix. `MenuBarController` owns the status item and sets one picture on it.
- **Menu (`DictatorMenu`, `MenuBarController`):** a real `NSMenu`, so the app being typed in keeps its cursor and the keyboard and VoiceOver work. It opens on `MenuCard`, a small stage: the state or the day's line, how to start, and today's words. The card is a live view in a menu item (`MenuCardView`), so it reaches both edges however wide the menu gets, and it lights up under the pointer. Never set the menu's width by a picture. Submenu titles carry their current value; long microphone names are shortened in the middle.
  - **Wordmark:** "Dictator" in the serif. Logo files use Source Serif 4 outlines (`outlines.json`), since New York can't be shipped as artwork; the app uses New York.
- **Setup tour:** the hub's frame, small: a stage (`onboardingStageHeight`) with the logo, the step's title and silk that follows whichever microphone is on, and a sheet over it. Progress, Skip setup, Back and Continue share the footer.
- **About:** the logo on a stage with the version, then the notices.
- **Disk image:** `Scripts/make-dmg.sh` lays the window out over `Scripts/brand/dmg-background.png`; the icon positions there and the arrow in `build.mjs` belong together.
- **Sidebar:** white words on the stage. The page you are on has the lit text cursor (`CursorBar`) beside it, which slides from row to row; its icon bounces once. Rows fade their fill on hover. Settings' section list works the same way on paper, with the cursor in `signal`.
- **History:** a record. The time hangs in the margin (`timeMargin`), the words are in the serif (`hkRecord`), the app and count are one quiet line below. Actions appear on hover and are always there for the keyboard and VoiceOver. The dictation that is open above is not repeated.

## Voice

Dictator knows what its name sounds like. The joke is dry, short, and always about words: dictation, orders, the record, the last word. `Wording.swift` holds the lines that appear in more than one place.

- **Where it plays:** the menu card (one line a day), page subtitles, empty states, the working line ("Taking it down…"), ranks (`SpeakerRank`), Style's "struck from the record", About's tagline.
- **Where it never plays:** errors, permissions, privacy, deletes, prices, buttons, VoiceOver labels and anything read while something is wrong. Those say what happened and what to do.
- **Limits:** one playful line on a screen, and a plain sentence beside it that carries the meaning. A reader who misses the joke misses nothing. Never refer to real dictators, politics or force. No exclamation marks.

## Components

- **Style (`CleanupProof`, `CleanupTrack`):** one sentence marked up like a proof, with its slips struck out, beside the three stops of cleanup. Tone is one `ToneRow` for each kind of app, with a sample in that tone.
- **Settings search (`SettingsIndex`):** a field on the stage; results replace the section and open the right one. Opening a result scrolls to the setting and lights it for a moment (`.findable`). Add an entry when a setting is added; `SettingsIndexTests` checks every title still exists.
- **Ranks (`SpeakerRank`):** a title for the words dictated so far, on Insights' stage, in the profile popover and in the milestone notice.
- **Empty states:** `EmptyState` puts its glyph on a lifted tile over a silent ribbon.

- **Stage panel:** `.stage(highlighted:) { SilkView(…) }` makes a small stage inside something else (the menu card, the profile popover, About). The hub's own stage is the window (`HubStage`). `StageStatus` is the lit dot and line beside a running meeting's Stop button, `StageButtonStyle` the cream button, `RaisedKey` a key set into Home's headline.
- **App icons:** `AppTile` shows the app a dictation went into, looked up by name on this Mac; an initial when the app isn't here, the microphone when the words stayed in Dictator.
- **Page:** every hub page is a `HubPage`; see The bands. The Silent Lab's pages still use `PageColumn` and `PageHeader`, with `PageWash` behind the title.
- **Rail:** a list down the sheet's left side made of `RailRow`s (a soft sage fill when chosen). Used by Transforms and Meeting notes.
- **Growing editor (`GrowingEditor`):** text you can edit where it stands, with no box. It is as tall as its words, and scrolls by itself past `longest` characters so a long transcript stays cheap.
- **Segmented choice (`SegmentedChoice`):** two to four short options, one of them raised.
- **Sections:** `SectionTitle(_:subtitle:trailing:)` is the one in-page heading (`hkDisplayBand`, at least `fieldHeight` tall so a search field or icon button beside it never changes the row). `PageSection` adds its content `sectionTitleGap` below; `SettingsGroup` titles use `SectionTitle` too.
- **Surfaces:** `surface(_ style:radius:)` draws fill + edge; `card(padding:style:)` adds `cardPadding` and full width. Styles: `.lifted` (the default: `LiftedShape`), `.outlined` and `.wellOutlined` for a box inside something else, `.selected`, `.tinted`, `.soft`. Also `SettingsGroup`, `GroupRow`, `ListGroup`, `RowDivider`.
- **Selectable cards:** `SelectableCard` inside `CardGrid`, a `Grid` whose rows take their tallest card's height with `gridGap` gutters.
- **Rows:** `SettingsRow` (label, short detail that wraps in full, capped at `detailWidth`, right-aligned control, ≥ `rowMinHeight`), `GroupRow`, `ListRow` (hover fill and actions, ≥ `listRow`).
- **Controls:** `PrimaryButtonStyle(tint:foreground:)`, `SecondaryButtonStyle(minWidth:)`, `DestructiveButtonStyle`, `IconButtonStyle` (`fieldHeight` square), `ToolbarButtonStyle`, `MenuPicker`, `RowToggle`, `UnderlineTabs`, `SearchField` (Home history, Files, Meeting notes, Vocabulary; `autofocus` when a button opens it), `Keycap` / `KeycapShortcut`.
- **Deletes:** remove at once and offer `UndoBar` for a few seconds. Ask first only for deletes that can't be undone, such as clearing all history or a meeting note.
- **Live words:** `FollowingScroll` keeps growing text at its newest words, and stops while the reader has scrolled up.
- **Insights:** the word count on the stage with your rank. `VoiceYearChart` draws the year as one voice, a line for each day (`VoiceYear` does the sums), with the day under the pointer read out. Then four figures with rules between them, and `ShareBar`, one bar split by kind of app.
- **Meeting notes:** the clock on the stage while it records, the minutes in the rail, the open note as a document. Earlier notes stay readable during a recording; "Being said now" leads the rail.
- **Vocabulary:** words set in columns like a dictionary, under their first letter (`DictionaryColumns` balances them).
- **Files:** the band is the drop zone, and the whole page takes a drop.
- **Languages sheet:** `LanguagePickerSheet` on `sheet`: a `well` search field, a `signalSoft` "Selected" chip, and a 3-column grid of `LanguageTile`s.
- **Sheets:** `EditorSheet` (`hkSheetTitle`, subtitle, close, footer note, Cancel + primary; `sheetWidth`), `SheetField` (`well`, hairline, `signal` focus ring), `SheetNotice` (`danger`); inline `TextEditor`s use `.editorField()`.
- **Live level:** `LiveLevel` reads the mic level in its own body; never read `audio.level` in a page body.
- **Silent Lab:** `LabProgress`, `LabHero`, `HeroMetric`.
- **Motion:** `BreathRibbon` (`Ambient.swift`), `SilkView` (`Stage.swift`), `StateIcon`, `StatusChip`, `SectionLabel`.

### Literals that stay

Only these keep numbers of their own: motion maths (`Ambient.swift`, `Motion*.swift`, `SilkLayerView.Feel`, the patterns in `SilkPattern.swift`, spring and stagger values, `Reveal` distance), illustrations (`BreathRibbon`, `Keycap` and `RaisedKey` proportions, Onboarding's large `LiveKeycap`), chart geometry (`VoiceYearChart`, `ShareBar`, `SignalPlot`), the toolbar's notice badge, colour opacities that encode data, and the pill, whose `FloatingPill.Metrics` grid is its own token source.

## Open items

- Pill hover hints, Esc, hold-to-talk (meter only) and the meter moving with real speech still need checking live, with a person speaking.
