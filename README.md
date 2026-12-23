# FocusPad

A standalone macOS focus panel: one Task, its Context notes, and a Timer or Stopwatch in a
small window that stays above every other window on every Space. Built with Swift 6 +
SwiftUI/AppKit, no dependencies, no accounts, no network. Everything is stored locally as
plain JSON.

This is a clean v2 rebuild of the single-file AppKit Focus Pad — same feature set and the
same on-disk data format (v1's `focus.json`, `sessions.jsonl`, `notes.json`,
`templates.json` keep working), with its own **"Ink & Coral"** look: warm neutral charcoal
(dark) or warm paper (light), clean sans-serif titles, a coral-red accent, an SF Mono
instrument clock that turns coral while time is flowing, and a ledger-style Sessions/Insights
drawer. Structured as a Swift Package (logic library + app + tests), with unit tests, an
in-app self-test, and reproducible light/dark snapshots.

## Demo

<p align="center">
  <img src="docs/images/demo.gif" width="640" alt="FocusPad demo: a paused 25 minute timer starts, an interruption is logged, the Sessions drawer slides out, then Insights, the drawer closes and the timer pauses.">
</p>

Paused → start (the clock turns coral and the top edge fills) → log an interruption with the
Interrupt button → Sessions drawer → Insights drawer → close → pause.
Recorded from the real app with `tools/demo-gif.sh` (scripted `APP_DEMO=1` run).

## Screenshots

Every state in both appearances (real captures, light and dark follow the Mac):

**Focus panel — Timer running**

| Dark | Light |
| --- | --- |
| <img src="docs/images/panel-timer-dark.png" width="330" alt="Focus panel, dark, timer running at 09:45 of 25 minutes"> | <img src="docs/images/panel-timer-light.png" width="330" alt="Focus panel, light, timer running at 09:45 of 25 minutes"> |

**Focus panel — Stopwatch running**

| Dark | Light |
| --- | --- |
| <img src="docs/images/panel-stopwatch-dark.png" width="330" alt="Focus panel, dark, stopwatch at 1:10:54"> | <img src="docs/images/panel-stopwatch-light.png" width="330" alt="Focus panel, light, stopwatch at 1:10:54"> |

**Context editor with the Format Bar open and nested lists (`1.` → `1a.`, `1b.`, checkbox)**

| Dark | Light |
| --- | --- |
| <img src="docs/images/format-bar-dark.png" width="330" alt="Context editor with Format Bar, dark: heading, numbered item, nested 1a and 1b items, checked checkbox"> | <img src="docs/images/format-bar-light.png" width="330" alt="Context editor with Format Bar, light: heading, numbered item, nested 1a and 1b items, checked checkbox"> |

**Sessions drawer**

| Dark | Light |
| --- | --- |
| <img src="docs/images/sessions-dark.png" width="660" alt="Sessions drawer beside the panel, dark, with six saved sessions"> | <img src="docs/images/sessions-light.png" width="660" alt="Sessions drawer beside the panel, light, with six saved sessions"> |

**Insights drawer**

| Dark | Light |
| --- | --- |
| <img src="docs/images/insights-dark.png" width="660" alt="Insights drawer beside the panel, dark: 1h 23m focus, 3 sessions, 1 interruption, seven-day chart, today's sessions, Copy Summary"> | <img src="docs/images/insights-light.png" width="660" alt="Insights drawer beside the panel, light: 1h 23m focus, 3 sessions, 1 interruption, seven-day chart, today's sessions, Copy Summary"> |

## Features

- **Always-on-top floating panel** on every Space, including over full-screen apps, with no
  Dock icon and no app switching. Show/hide from anywhere with **⌃⌥F**.
- **One Task + Context**: a clean sans-serif Task title and a plain-text Context editor with
  Markdown-ish styling (headings `# `, quotes `> `, bullets `• `/`- `, numbered `1. `,
  checkboxes `☐ `/`[ ] `, `**bold**`, `*italic*`, `~~strikethrough~~`, `` `code` ``).
  Lists are drawn as real controls over the plain text: coral bullet dots, coral numbered
  markers, and bold rounded-square coral checkbox outlines (filled coral with a white SF
  Symbol checkmark when checked; click to toggle, checked lines get a subtle strikethrough).
- **Nested lists** (2 spaces per level, up to two levels): **Tab** nests an item and
  switches its marker — bullets become `• ` → `◦ ` → `▪ `, numbered items become
  `1. ` → `1a. `, `1b. ` → `i. `, `ii. `, and checkboxes stay checkboxes; sequence values
  are derived from the siblings above, so children of `2.` start at `2a.`. **Shift-Tab**
  (or Backspace right after the marker) moves an item back out and relabels it
  (`1a.` → `2.`, `i.` → `1b.`). Return continues the sub-sequence (`1a.` → `1b.`, `i.` →
  `ii.`), and on an empty nested item it outdents first. Shorthand (`- `, `[ ] `, …)
  converts at any indent level.
- **Stopwatch and Timer in one transport rail**: the compact row holds the mono clock, an
  icon-only Mode toggle (Stopwatch / Timer), the Preset chip (5 / 15 / 25 / 50 / 90 min)
  and the Start/Pause button. Start is an ink chip while resting and coral while time
  is flowing; the clock turns coral too. A slim **progress edge** runs along the very
  top of the panel — it fills with Timer progress, sweeps once a minute for the Stopwatch,
  and hides while resting — so the clock never needs a hero block.
- **Interruptions**: one click (or ⌘I) logs a distraction with a soft system tick sound
  ("Tink"); the count is kept with the Session and shown in Insights in mustard, separate
  from coral time.
- **Format Bar** (`T` button or ⌥⌘,): heading cycler, bold, italic, strikethrough, code,
  bullet / numbered / checklist. Heading replaces a list marker; numbered items and
  checklists continue the sibling sequence.
- **Sessions drawer** (⌘P): saved Sessions newest first as hairline rows with sans titles,
  `+ New Session` (⇧⌘N), click to load, Delete. The open Session is tinted and badged.
- **Insights drawer** (⌘H): a single ledger strip with FOCUS / SESSIONS / INTERRUPTIONS
  totals for the chosen day, a seven-day bar chart (quiet ink columns, coral selected
  day), that day's Sessions as hairline rows with a live row, `‹ Today ›` day stepping, and
  **Copy Summary** as Markdown.
- **Menu-bar item**: show the panel, start/pause, reset, Sessions, Insights, start a Template
  (Deep Work · 50m, Code Review · 25m, Personal Care · stopwatch, plus your own via
  **Save Current as Template**), a scrolling Task ticker beside the clock (display-synced at
  the screen refresh rate, drawn at backing resolution so it stays crisp on Retina,
  time-based 24 pt/s speed; honours Reduce Motion), Launch at Login, Send Feedback… (opens
  the bug/feature-suggestion Google Form), Quit.
- **Compact by default** (340 × 420, minimum 324 × 396) so it stays out of the way while
  always on top — and the notes get the room the old hero block used to take. Drawers slide
  out beside it and briefly grow a shorter panel to 536 pt, keeping the top edge, then
  restore the exact panel frame on close. Resize from any edge or the **corner grip** (a
  real 24 pt control: diagonal resize cursor, drags live in screen coordinates with no corner
  feedback, steps aside while a drawer is open); the frame is remembered.
- **Ink & Coral identity**: warm neutral charcoal dark mode,
  warm neutral paper light mode, warm ink text, one coral-red accent for running / done /
  live / selected, mustard only for interruptions. SF Pro sans for Task, headings and
  drawer/session titles; SF Mono reserved as the instrument voice for the clock, stat
  numbers and the `FOCUS` wordmark.
- **Light and dark** follow the Mac, including Increase Contrast and Reduce Motion (static
  live dot, fading drawer, no press scale, no clock roll, no pulse, no ticker).

## Usage

### Install and open

1. Build and install: `./build.sh --open` (see [Build and run](#build-and-run)). The app is
   installed to `~/Applications/FocusPad.app` and opens the panel top-right of the screen.
2. FocusPad lives in the menu bar (timer glyph) and has no Dock icon. Click the icon to open
   its menu: **Show FocusPad**, **Sessions…**, **Insights…**, **Start / Pause**, **Reset
   Session**, **Start Template ▸**, **Save Current as Template**, **Show Task in Menu Bar**,
   **Launch at Login**, **Send Feedback…**, **Quit FocusPad**.
3. Press **⌃⌥F** from any app to show or hide the panel. **Esc** closes an open drawer first,
   then hides the panel; **⌘W** hides it directly.

### The panel, top to bottom

1. **Header** — the live mark and `FOCUS` wordmark, **Reset** (↺) and **Hide** (✕).
   The live mark is a breathing coral dot while running, a pause glyph when paused, a check
   when done, and a quiet ring when resting.
2. **Transport rail** — the mono **clock**, the **Mode toggle** (stopwatch / timer icons;
   hover for tooltips), the **Preset chip** (`25m` ▾, Timer only, with a check on the
   current choice) and the round **Start / Pause** button. The thin line on the top edge of
   the window is the **progress edge**.
3. **Task** — what you are working on. Type and it saves itself.
4. **Context** — your notes for this Session (plain text, styled as you type).
5. **Format Bar** — appears under the Context when you press `T` or ⌥⌘,.
6. **Footer** — quiet actions **Sessions**, **Interrupt** (with its count badge), **Insights**;
   below them the status line ("Counting down · ⌘R to reset", "Paused · ⌘⏎ to resume",
   "Done · ⌘⏎ starts again", or a brief "Saved"), the word count, and the `T` Format Bar toggle.
   The bottom-right corner is the **resize grip**.

### Writing Context

- Type freely. **Return** starts a new line; headings (`# `, `## `, `### `) render bold;
  `> ` makes a quote; shorthand `- ` / `* ` becomes a bullet, `[ ] ` / `- [ ] ` a checkbox,
  `[x] ` a checked box, as soon as you type the space.
- **Lists**: Return continues the same kind at the same level (`1.` → `2.`, `1a.` → `1b.`,
  `i.` → `ii.`). **Tab** nests the item and changes its marker (`•` → `◦` → `▪`;
  `1.` → `1a.` → `i.`; checkboxes stay checkboxes). **Shift-Tab** or Backspace right after
  the marker moves it back out and relabels it (`1a.` → `2.`, `i.` → `1b.`). Return on an
  empty nested item outdents it; Return on an empty top-level item ends the list.
- **Checkboxes**: click the box to toggle ☐ / ☑; checked text dims and gets a light
  strikethrough. Checkbox markers work at every level.
- **Inline styles**: select text (or not) and use the Format Bar / Format menu:
  heading cycler (`AA`), **Bold** `**…**`, *Italic* `*…*`, Strikethrough `~~…~~`,
  `Code`. The Format Bar also has Bullet / Numbered / Checklist buttons that act on the
  current line and continue the sibling sequence. `⌘⇧8` / `⌘⇧7` / `⌘⇧9` apply bullet /
  numbered / checklist directly.
- Wrapped list lines hang under the text column, not under the marker.
- Everything autosaves; ⌘S forces a save and flashes "Saved" in the status line. The open
  Session is also a saved note in the Sessions drawer as you type.

### Timer and Stopwatch

- **Stopwatch** counts up from zero. **Timer** counts down from the Preset chip: 5, 15, 25,
  50 or 90 minutes (pick another from the `25m` ▾ menu; choosing a Preset while paused resets
  a Timer to full).
- **Start / Pause**: the round button or **⌘⏎**. While running, the clock and Start button
  turn coral and the progress edge fills (Timer) or sweeps each minute (Stopwatch).
- **Done**: a Timer that reaches zero chimes and shows `00:00`, a full coral edge, a check
  by FOCUS and "Done · ⌘⏎ starts again"; the Session is logged for Insights. Press Start
  again or Reset to continue.
- **Reset (⌘R)** logs a live Session of at least one second to Insights, then clears the Task,
  Context, clock and interruption count for a fresh Session.
- **Switch mode** (Stopwatch ↔ Timer): pauses the clock, logs the Session if it ran for 60
  seconds or more, and resets elapsed time. Stopwatch keeps the Timer's Preset for later.
- Logging a completed or reset Session updates the Sessions count in the footer and the
  Insights drawer immediately.

### Interruptions

- Click **Interrupt** in the footer or press **⌘I** whenever you get pulled away. You hear a
  soft system tick, feel a light haptic, and the mustard count badge next to Interrupt
  increments (it shows from 1 up). Interruptions are stored on the Session; Reset and New
  Session clear them for the next task. Insights totals them per day, and each Session row
  shows a ⚡ count when it had any.

### Sessions drawer (⌘P)

- Click **Sessions** in the footer or press **⌘P**. The drawer slides out on whichever side
  of the panel has room (left if the panel sits at the right of the screen) and the panel
  stays where it is. Press ⌘P again, click ✕ or press Esc to close; the panel returns to its
  exact size and place.
- **+ New Session** (⇧⌘N) saves the current Session if it has tracked time, clears the panel
  for a fresh task, and keeps the drawer open with the list refreshed.
- **Load** a saved Session by clicking its row; the open Session is tinted coral and marked
  **Active**. **Delete** removes a saved Session with its ✕ (if it was active, the panel
  text stays but is no longer linked to a note).
- The caption shows when the newest Session was auto-saved; the list has a small gutter so
  the scrollbar never covers the ✕ buttons.

### Insights drawer (⌘H)

- Click **Insights** or press **⌘H**. Use ‹ › to step to earlier days (› stops at today);
  click the day label to jump back to Today.
- **FOCUS / SESSIONS / INTERRUPTIONS** totals for the selected day (today includes the live
  Session). **Sessions today** lists that day's Sessions newest first, with a coral live row
  ("now" while running, "paused" while the clock is stopped), durations, and ⚡ interruption
  counts.
- The **seven-day chart** shows the last seven days; the selected day is the coral column.
- **Copy Summary** copies a Markdown summary for the selected day to the clipboard and
  briefly shows "Copied": totals plus one bullet per Session (time · Task · duration ·
  interruptions).

### Menu bar, Templates and the Task ticker

- The menu-bar item mirrors the essentials: Show FocusPad (⌃⌥F), Sessions (⌘P), Insights
  (⌘H), Start / Pause, Reset Session, and Quit (⌘Q).
- **Start Template ▸** loads a saved Template's Task, Context, Mode and Preset and starts it
  right away: `Deep Work · 50m`, `Code Review · 25m`, `Personal Care · stopwatch`.
  **Save Current as Template** adds the current Task/Context/Mode/Preset under the Task
  name (or updates a Template with the same name) and adds it to the menu.
- **Show Task in Menu Bar** (on by default): while a timer or stopwatch is running with a
  long Task title, the title scrolls beside the time in the menu bar at display refresh
  rate (24 pt/s). With Reduce Motion on, the title is shown truncated and static instead.
- **Launch at Login** registers the app with macOS's login items.
- **Send Feedback…** opens the Google Form for bug reports and feature suggestions in your
  default browser.

### Resizing, moving and appearance

- Drag any edge of the panel (8 pt zone) or the **corner grip** (three diagonal strokes, with
  the diagonal resize cursor) to resize. The top edge stays put when you drag the bottom,
  the minimum is 324 × 396, the grip steps aside while a drawer is open, and the frame is
  remembered for next launch.
- Drag anywhere on the panel background to move it. The panel stays on every Space and
  floats over full-screen apps. With the dock/menu auto-hide it sits below the menu bar.
- Light or dark follows the Mac's appearance; Increase Contrast and Reduce Motion are
  honoured. A saved frame from an older default size is replaced once on upgrade.

### Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| Show / hide panel | ⌃⌥F (global), or menu-bar item → Show FocusPad |
| Start / pause | ⌘⏎ |
| Reset Session (archives if ≥ 1 s) | ⌘R |
| Log an interruption | ⌘I |
| Save Note now | ⌘S |
| New Session (saves current, clears) | ⇧⌘N |
| Sessions drawer | ⌘P |
| Insights drawer | ⌘H |
| Format Bar | ⌥⌘, or the `T` button |
| Hide panel | Esc (closes a drawer first), ⌘W |
| Heading / Bold / Italic / Strikethrough / Code | Format menu or Format Bar |
| Bullet / Numbered / Checklist line | ⌘⇧8 / ⌘⇧7 / ⌘⇧9 |
| Nest a list item (sub-point) | Tab |
| Move a list item one level out | ⇧Tab, or Backspace right after the marker |
| Undo / Redo / Cut / Copy / Paste / Select All | ⌘Z / ⇧⌘Z / ⌘X / ⌘C / ⌘V / ⌘A |
| Quit | ⌘Q |

Nested markers by level (2 spaces per level):

| Kind | Level 0 | Level 1 | Level 2 |
| --- | --- | --- | --- |
| Bullet | `• ` filled dot | `◦ ` hollow ring | `▪ ` small square |
| Numbered | `1. `, `2. ` | `1a. `, `1b. ` (parent number + letter) | `i. `, `ii. ` (lowercase roman) |
| Checklist | `☐ ` / `☑ ` | `☐ ` / `☑ ` | `☐ ` / `☑ ` |
| Heading / Quote | `# `… / `> ` | — | — |

### Data, backup and reset

Everything lives locally in `~/Library/Application Support/FocusPad/`:

```text
focus.json      current Task, Context, Mode, Preset, clock, interruptions
sessions.jsonl  one SessionRecord per line (focus, detail, seconds, mode, target, interruptions, endedAt)
notes.json      saved Sessions for the Sessions drawer, newest first (id, title, detail, savedAt)
templates.json  menu-bar Templates (id, name, title, detail, mode, target, pinned)
panel.pid       single-instance lock
```

- Back up or move your history by copying that folder. To start completely fresh, quit
  FocusPad and move the folder aside; it is recreated on next launch.
- UserDefaults store `PanelFrame` + `PanelFrameVersion` and `ShowTaskInMenuBar`.
- If a v1 `FocusPadPro/` folder with notes exists, it is migrated once; legacy
  `parking.json` items import into `notes.json`. v1 files are read as they are.
- Launching a second copy just brings up the running panel (single instance).

### Troubleshooting

- **⌃⌥F does nothing**: another app owns the shortcut. Use the menu-bar item → Show FocusPad
  (the app logs a note when registration fails).
- **Panel hidden and no menu-bar icon**: it is a menu-bar app (no Dock icon); check the menu
  bar's hidden-items area or relaunch the app.
- **Launch at Login didn't stick**: macOS requires the app to live in a stable location
  (`~/Applications` or `/Applications`); toggle it from the menu-bar menu after moving it.
- **Garbled main menu names**: only relevant while `FocusPad` owns the keyboard; press Esc
  to hide the panel.

## Build and run

Requires macOS 15 or later and Swift 6.2 (Xcode 26 command-line tools).

```sh
./build.sh --open        # release build, sign (ad hoc or Apple Development), install to ~/Applications/FocusPad.app, open
./build.sh --debug       # debug build, install
```

Useful flags: `--support-dir <path>` (use another data folder), `--notes` / `--stats` (open a
drawer at launch), `--hidden` (start without showing the panel). `APP_DEMO=1` with
`--support-dir` plays the scripted README demo.

## Checks

```sh
swift test --scratch-path ~/Library/Developer/FocusPad/test-build   # FocusPadKit unit tests (62)
./tools/selftest.sh      # 69 in-app checks on a fresh /tmp store; prints PASS/FAIL, exits 0 or 1
./tools/snap.sh          # light + dark PNGs of every state → /tmp/FocusPad-shots
./tools/grid-lint.sh     # flags raw spacing/size numbers off the 4 pt grid
swift tools/check-layout.swift /tmp/FocusPad-shots/*-layout.json   # layout probes
./tools/icon_review.sh   # renders every icon look (Default, Dark, Tinted, Clear, 32, 16) → /tmp/FocusPad-icon.png
./tools/demo-gif.sh      # re-records docs/images/demo.gif from the real app (needs ffmpeg)
```

Snapshot states: `panel-timer`, `panel-stopwatch`, `panel-paused`, `panel-done`,
`format-bar`, `panel-empty`, `sessions`, `sessions-empty`, `insights` (each light and dark;
limit with `APP_SNAPSHOT_STATES=panel-timer,sessions ./tools/snap.sh`). The README images in
`docs/images/` are copies of `panel-timer`, `panel-stopwatch`, `format-bar`, `sessions` and
`insights` in both modes.

## Layout

```text
FocusPad/
├── Package.swift              Swift 6.2 package: FocusPadKit (logic) + FocusPad (app) + tests
├── Info.plist.in              bundle id com.madhusm.focuspad, LSUIElement, macOS 15+
├── build.sh                   swift build → .app bundle → icon → codesign → ~/Applications
├── Icon/AppIcon.icon/         Icon Composer file (dial.svg + face.svg, coral automatic gradient)
├── Resources/                 generated by tools/make_icon.sh (not committed)
├── Sources/
│   ├── FocusPadKit/           SessionState, SessionRecord/SavedNote/Template, TimerMath,
│   │                          TimerEngine, Stats, ClockFormat/Humanize, MarkdownText, FocusStore
│   └── FocusPad/              FocusPadApp, AppModel, Panel/, System/, UI/, SelfTest, Snapshot, Demo
├── Tests/FocusPadKitTests/    62 Swift Testing tests for the Kit
├── tools/                     build-time and verification scripts (+ demo-gif.sh)
├── docs/images/               README screenshots (dark + light) and the demo GIF
└── docs/images/               README screenshots (dark + light) and the demo GIF
```
