# FocusPad

A small floating focus panel for macOS: one Task, its Context notes, and a Timer or Stopwatch
in a window that stays above every other window, on every Space. Made for people who lose the
thread when they switch between apps, chats and meetings, and who want quick notes tied to the
work at hand.

- No account, no network, no tracking. Everything stays on your Mac as plain files.
- Light and dark follow your Mac, including Increase Contrast and Reduce Motion.
- Free and open source under the [MIT License](LICENSE).

## Demo

<p align="center">
  <img src="docs/images/demo.gif" width="640" alt="FocusPad demo: a paused 25 minute timer starts, an interruption is logged, the Sessions drawer slides out, then Insights, the drawer closes and the timer pauses.">
</p>

Paused → start (the clock turns coral and the top edge fills) → log an interruption with the
Interrupt button → Sessions drawer → Insights drawer → close → pause.

## Screenshots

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

## Install

Requires macOS 15 Sequoia or later. FocusPad is signed and notarized by Apple.

### Homebrew

```sh
brew install --cask smmadhu/tap/focuspad
```

- Update: `brew upgrade --cask focuspad`
- Uninstall: `brew uninstall --cask focuspad` (add `--zap` to also delete your notes and
  history)

### Download the DMG

1. Download the latest `FocusPad-<version>.dmg` from
   [Releases](https://github.com/smmadhu/FocusPad/releases/latest).
2. Open the DMG and drag **FocusPad** into **Applications**.

To update, download the new DMG and replace the app in Applications. Your notes and history
are kept.

### First launch

1. Open FocusPad from Applications or Spotlight. The panel appears at the top right of the
   screen, and a timer icon appears in the menu bar. There is no Dock icon.
2. Press **⌃⌥F** in any app to show or hide the panel.

## Features

- **Always on top, never in the way**: the panel floats over every app and full-screen
  window on every Space, without switching apps. Compact by default (340 × 420), resizable
  from any edge or the corner grip, and it remembers where you put it.
- **One Task + Context notes**: a Task title and a notes editor that autosaves as you type.
  It understands light Markdown: headings, quotes, bullets, numbered lists, checkboxes,
  **bold**, *italic*, ~~strikethrough~~ and `code`, with nested lists two levels deep.
- **Stopwatch or Timer**: count up, or count down from 5, 15, 25, 50 or 90 minutes. A thin
  coral line along the top of the panel shows progress, and a chime plays when a Timer ends.
- **Interruptions**: one click or **⌘I** logs a distraction, so you can see how often you
  were pulled away.
- **Sessions**: every Task and its notes is saved as a Session you can reopen later.
- **Insights**: focus time, Sessions and Interruptions per day, a seven-day chart, and a
  Markdown summary you can copy into a standup note, journal or timesheet.
- **Menu bar**: the time (and optionally the Task) beside the menu-bar icon, plus quick
  controls and Templates for routines you repeat.

## Using FocusPad

### The panel

From top to bottom:

1. **Header**: a status mark beside `FOCUS` (a pulsing coral dot while running, a pause
   symbol when paused, a check when done), **Reset** ↺ and **Hide** ✕.
2. **Transport rail**: the clock, the **Mode** toggle (Stopwatch / Timer), the **Preset**
   chip (Timer only) and **Start / Pause**.
3. **Task**: what you are working on.
4. **Context**: your notes for this Session.
5. **Footer**: **Sessions**, **Interrupt** (with its count), **Insights**, then a status line,
   the word count, and `T` to show the Format Bar. Drag the bottom-right corner to resize.

### Writing notes

- Shorthand converts as you type: `- ` or `* ` makes a bullet, `[ ] ` a checkbox, `[x] ` a
  checked box, `1. ` a numbered list, `> ` a quote, `# ` / `## ` / `### ` a heading.
- **Return** continues the list (`1.` → `2.`). Return on an empty item ends the list.
- **Tab** nests an item (`•` → `◦` → `▪`, `1.` → `1a.` → `i.`). **Shift-Tab**, or Backspace
  right after the marker, moves it back out.
- Click a checkbox to tick it.
- The **Format Bar** (`T` or ⌥⌘,) has buttons for heading, bold, italic, strikethrough,
  code, bullets, numbered lists and checklists. **⌘⇧8 / ⌘⇧7 / ⌘⇧9** add a bullet, number or
  checkbox to the current line.
- Notes are saved automatically. **⌘S** saves at once and shows "Saved".

### Timer and Stopwatch

- **Stopwatch** counts up. **Timer** counts down from the Preset you pick on the chip.
- **⌘⏎** or the round button starts and pauses. The clock turns coral while time is running.
- When a Timer reaches zero it chimes, shows "Done", and logs the Session in Insights.
  Press Start to go again.
- **Reset (⌘R)** logs the current Session (if it ran at least a second) and clears the panel
  for the next task. The notes stay available in Sessions.
- Switching between Stopwatch and Timer logs the Session if it ran a minute or more, then
  starts the clock from zero.

### Interruptions

Click **Interrupt** or press **⌘I** whenever something pulls you away. A soft tick plays and
the count beside Interrupt goes up. The count is saved with the Session and shown in Insights.

### Sessions (⌘P)

- Opens beside the panel, on whichever side has room. Sessions are listed newest first.
- Click a Session to reopen its Task and notes. The open one is marked **Active**.
- **+ New Session (⇧⌘N)** logs the current Session and gives you a blank panel.
- ✕ deletes a saved Session. Your Insights history is not affected.

### Insights (⌘H)

- **Focus**, **Sessions** and **Interruptions** for the selected day. Today includes the
  Session that is running now.
- ‹ › steps through earlier days. Click the date to jump back to Today.
- The seven-day chart shows focus time per day.
- **Copy Summary** copies the day as Markdown, ready to paste.

### Menu bar and Templates

- The menu-bar icon shows the running time, and the Task when **Show Task in Menu Bar** is
  on. A long Task scrolls gently beside the time.
- Its menu has Show FocusPad, Sessions, Insights, Start / Pause, Reset Session, Launch at
  Login, Send Feedback…, and Quit.
- **Start Template** starts a ready-made routine: Deep Work · 50m, Code Review · 25m, or
  Personal Care · stopwatch. **Save Current as Template** adds your own from the panel.

### Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| Show / hide panel (from any app) | ⌃⌥F |
| Start / pause | ⌘⏎ |
| Reset Session | ⌘R |
| Log an interruption | ⌘I |
| Save now | ⌘S |
| New Session | ⇧⌘N |
| Sessions | ⌘P |
| Insights | ⌘H |
| Format Bar | ⌥⌘, |
| Bullet / Numbered / Checklist line | ⌘⇧8 / ⌘⇧7 / ⌘⇧9 |
| Nest / un-nest a list item | Tab / ⇧Tab |
| Close drawer, then hide panel | Esc |
| Hide panel | ⌘W |
| Quit | ⌘Q |

## Your data

Everything is stored on your Mac in `~/Library/Application Support/FocusPad/`. Nothing is sent
anywhere.

- **Back up** by copying that folder.
- **Start fresh** by quitting FocusPad and moving the folder aside. It is created again on the
  next launch.
- **Uninstall** by quitting FocusPad, deleting it from Applications, and deleting that folder
  (with Homebrew: `brew uninstall --zap --cask focuspad`).

## Troubleshooting

- **⌃⌥F does nothing**: another app may use the same shortcut. Use the menu-bar icon →
  Show FocusPad instead.
- **No panel and no menu-bar icon**: FocusPad has no Dock icon. Check the menu bar's hidden
  items, or open FocusPad again from Applications.
- **Launch at Login doesn't stick**: make sure FocusPad is in the Applications folder, then
  turn it on again from the menu-bar menu.

## Feedback

Found a bug or have an idea? Use **Send Feedback…** in the menu-bar menu, or
[open an issue](https://github.com/smmadhu/FocusPad/issues).

## License

FocusPad is free software under the [MIT License](LICENSE): you may use, copy, modify, merge,
publish, distribute, sublicense and sell copies, as long as the copyright and license notice
are kept.
