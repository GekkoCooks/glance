# Glance — Design

Date: 2026-12-08
Status: Draft, awaiting review

## 1. Purpose

Keeping track of to-dos, reminders and tasks across a day is hard when they live in an app you have to go and open. Glance is a minimal macOS panel that floats above everything, toggles with one keystroke, and shows what needs doing — backed entirely by Apple Reminders so the same tasks are on iPhone, Watch and Siri.

**Success:** after a week of use, tasks stop getting forgotten and opening Glance is a reflex.

**Platform:** macOS only (developed on macOS 27.2, Swift 6.4, Xcode). Native Swift/SwiftUI app.

## 2. Non-goals

- No storage of its own: Apple Reminders is the only source of truth.
- No priorities, notes, subtasks, tags or creating recurrence rules in the panel. Existing recurring reminders display and complete normally.
- No calendar events, no Google integration.
- No iOS/iPadOS app (the Reminders sync covers mobile).

## 3. Window and behavior

### 3.1 Panel
- A non-activating floating panel (`NSPanel`) at floating window level, visible on all Spaces and over full-screen apps.
- Default size 340 × 420 pt, placed 12 pt in from the top-right of the main screen's visible area.
- **Freely resizable from every edge and corner**, with a sensible minimum (~260 × 160 pt) and no maximum beyond the screen.
- **Freely movable anywhere** by dragging its background/tab bar.
- Size and position persist across launches (frame autosave). If the saved frame is off-screen (e.g. a display was disconnected), it resets to the default position.
- Rounded corners, system vibrancy (frosted glass), follows light/dark mode.
- When content exceeds the panel height, the task list scrolls; the tab bar and input field stay fixed.

### 3.2 Layout (top to bottom)
```
┌──────────────────────────────────┐
│ [Today 4] [Long Term] [College]  │  tab bar (Today shows remaining count)
│ ＋ Add a task…                    │  input field
│    📅 Tomorrow, 6:00 AM           │  live parse preview (only while a date is detected)
│ ○ Submit assignment    overdue   │
│ ○ Call bank            2:00 PM   │
│ ○ Buy groceries                  │
└──────────────────────────────────┘
```
If there are more tabs than fit the width, the tab bar scrolls horizontally.

### 3.3 Showing and hiding
- Global hotkey, default **⌥ Space**, toggles the panel. On show, the panel takes key focus with the cursor in the input field.
- **Esc** or the hotkey again hides the panel.
- Clicking into another app leaves the panel visible on top; that app gets keyboard focus. Pressing the hotkey while the panel is visible but not focused focuses it (rather than hiding it); pressing it while focused hides it.
- Menu bar item shows today's remaining count. Left-click shows the panel if hidden and hides it if visible. Right-click (or Control-click) opens its menu: **Settings…**, **Quit Glance**.
- No Dock icon (`LSUIElement`). Launches at login (toggle in Settings, on by default).

### 3.4 Keyboard
| Key | Action |
|---|---|
| ⌥ Space | Show/focus/hide panel |
| Esc | Hide panel (or cancel an in-progress edit) |
| ⌘1…⌘9 | Switch to tab 1–9 |
| ↑ / ↓ | Move selection through tasks (↓ from the input field enters the list; ↑ from the first task returns to the input) |
| Space | Toggle completion of selected task |
| Return | Edit selected task |
| ⌘⌫ | Delete selected task |
| ⌘Z / ⇧⌘Z | Undo / redo last action |
| ⌘, | Open Settings |

## 4. Tabs and Reminders sync

### 4.1 Permission
On first launch, request full access to reminders. Info.plist carries `NSRemindersFullAccessUsageDescription`. If access is denied or restricted, the panel shows a short explanation and a button that opens System Settings → Privacy & Security → Reminders. The panel re-checks access when it is next shown.

### 4.2 Today tab (always first, cannot be removed)
- Contents: all incomplete reminders, from all lists, whose due date is on or before the end of today.
- Order: overdue (due before today, or earlier today with a time already passed) first, oldest first, labelled "overdue" in red → today's reminders with a time, by time → today's reminders without a time, by creation date.
- Each row shows a small dot in its list's color.
- Adding here creates a reminder in the user's default Reminders list, due today (date-only) unless the input includes a date/time, in which case that date/time is used.

### 4.3 List tabs
- In Settings, the user ticks which Reminders lists get a tab and drags to reorder them.
- Contents: all incomplete reminders in that list.
- Order: dated reminders first, soonest first; then undated reminders by creation date (EventKit does not expose Reminders' manual drag order).
- Overdue items are labelled in red here too.
- Adding here creates a reminder in that list with no due date unless the input includes one.
- If a list is deleted in Reminders, its tab disappears and the selection falls back to Today. If renamed or recolored, the tab updates.

### 4.4 Sync model
- Glance keeps no task data. Every view is computed from Reminders.
- Glance observes `EKEventStoreChanged` and reloads when anything changes (iPhone, Siri, Reminders.app, other Macs). Reloads are coalesced (~250 ms) to avoid thrashing.
- Writes go to Reminders immediately; iCloud propagates them.
- At local midnight (and on wake from sleep / time zone change), Today is recomputed.

## 5. Adding and editing

### 5.1 Natural-language input
- As the user types, the parser runs on the text and, if it finds a date, shows a preview chip under the input ("📅 Tomorrow, 6:00 AM"). Return commits.
- The matched date phrase is removed from the title: "gym tomorrow 6am" → title "gym", due tomorrow 6:00 AM.
- Recognition is Glance's own small grammar (deterministic, testable against a fixed "now"; `NSDataDetector` cannot be given a reference date). Matching is case-insensitive and whole-word:
  - Days: "today", "tomorrow"/"tmrw"/"tmr", weekday names and abbreviations ("fri", "thurs", optionally preceded by "next"), "next week" (coming Monday), month + day ("dec 12", "12th dec", "december 12"), and "12/25" (month/day). An optional leading "on", "by" or "due" is consumed too.
  - A bare weekday means its next occurrence after today ("fri" typed on a Friday means next Friday). A month/day already past this year means next year.
  - Times: "6am", "6:30pm", "17:45", "at 5", "@5pm", "noon". A bare hour 1–7 without am/pm (e.g. "at 5", "5:30") means PM; 8–12 and two-digit forms like "09:30" are taken literally.
  - "tonight" → today 8:00 PM; "eod" → today 6:00 PM; "this weekend" → coming Saturday 10:00 AM (today if it is Saturday before 10 AM). An explicit time overrides these defaults ("tonight 9pm").
  - "in N min/minutes/h/hours" → now + N (with a time); "in N days" → that day, date-only (a time may be added: "in 3 days 5pm").
  - Invalid dates and times ("feb 30", "25:00") are left in the title as plain text.
- A phrase with a date but no time produces a date-only (all-day) due date; a phrase with a time but no date uses today, or tomorrow if that time has already passed today.
- **Escape hatches:** text inside double quotes is never parsed as a date ("read \"1984\""), and ⌥ Return adds the input verbatim with no date parsing.
- An empty title after stripping the date (e.g. input "tomorrow") is not allowed: the input keeps the text and nothing is added.

### 5.2 Editing
- Double-click a row or press Return on the selected row to edit inline. The field is prefilled with the title only. Return saves; Esc cancels. Text typed in the field goes through the same parser, so typing a date phrase changes the due date; with no date phrase, the due date is unchanged.
- Right-click (context menu) on a row:
  - **Due:** Today · Tomorrow · Next Week · Pick Date & Time… (small popover with date + optional time) · Remove Date
  - **Move to:** list of all Reminders lists (current one checked)
  - **Delete**
- Completing: click the circle or press Space. The row shows checked and fades out after ~2 s; clicking again within that window un-completes it.
- **Undo/redo** (⌘Z / ⇧⌘Z) covers complete, delete, rename, date change and move, via the panel's `UndoManager`. Undoing a delete recreates the reminder with the same title, list, due date and completion state.

## 6. Architecture

| Unit | Responsibility | Depends on |
|---|---|---|
| `AppDelegate` | Lifecycle, menu bar item with count, launch-at-login (`SMAppService`), no Dock icon | `PanelController`, `ReminderStore`, `Settings` |
| `FloatingPanel` / `PanelController` | The `NSPanel`: level, Spaces behavior, resizing on all edges, frame persistence and off-screen recovery, show/focus/hide logic | — |
| `HotkeyManager` | Registers/unregisters the global hotkey (Carbon `RegisterEventHotKey`, no extra permission), reports conflicts | — |
| `ReminderStoring` (protocol) | Interface: lists, reminders, add, complete/uncomplete, rename, setDue, move, delete, change stream | — |
| `EventKitReminderStore` | Real implementation on `EKEventStore`; observes changes and coalesces reloads | EventKit |
| `FakeReminderStore` | In-memory implementation for tests and SwiftUI previews | — |
| `TaskQuery` | Pure functions: Today membership, overdue detection, sorting for Today and list tabs, today count | — |
| `DateParser` | Pure: `parse(text, now, calendar) -> (title, due: DueDate?)` where `DueDate` is date-only or date+time | Foundation |
| `Settings` | `UserDefaults`-backed: hotkey, tab list identifiers + order, launch at login | — |
| Views | `PanelView`, `TabBar`, `TaskInputField` (+ preview chip), `TaskRow`, `TaskContextMenu`, `DueDatePicker`, `PermissionView`, `SettingsView` | view model |
| `PanelViewModel` | Selected tab, selection, editing state, pending fade-outs, undo registration; calls `ReminderStoring` | `ReminderStoring`, `TaskQuery`, `DateParser` |

`DateParser` and `TaskQuery` take `now` and `calendar` as parameters so they are deterministic in tests.

## 7. Error handling

| Situation | Behavior |
|---|---|
| Reminders access denied/restricted | Permission view with explanation + button to System Settings; re-check on next show |
| A write to Reminders fails | Optimistic UI change is reverted; a one-line message shows in the panel for ~4 s |
| Hotkey already registered by another app | Settings shows "Shortcut in use — choose another"; menu bar click still works |
| A tabbed list is deleted | Tab removed, selection falls back to Today |
| No tabs configured | Only Today is shown |
| Saved panel frame is off-screen | Reset to default top-right position |
| No default Reminders list | Add on Today uses the first writable list |
| Read-only list (e.g. some shared lists) | Hidden from "Move to" and from list tabs' add field |

## 8. Testing

**Automated (XCTest):**
- `DateParser`: ~40 cases with a fixed `now`, including relative words, weekdays, times with/without dates, the custom rules, past-time rollover to tomorrow, "fri" typed on a Friday evening, quoted text, "read 1984", date-only input, and empty-title rejection.
- `TaskQuery`: Today membership across lists, overdue detection at day boundaries, sort orders for Today and list tabs, count.
- `PanelViewModel` against `FakeReminderStore`: add on Today vs. list tab, complete + fade + un-complete, rename, set/remove due, move, delete, undo/redo of each, write-failure revert.

**Manual checklist:**
- Panel floats over a full-screen app and appears on every Space.
- Hotkey works from inside other apps; show/focus/hide transitions behave as in §3.3.
- Resize from all four edges and four corners; size and position survive relaunch; disconnecting a display recovers the panel.
- A change made on iPhone appears in the panel within seconds, and vice versa.
- Permission-denied path, launch at login, menu bar count.

## 9. Project

- Name: **Glance**. Location: `~/Downloads/Glance`.
- Swift package (opens in Xcode): `GlanceCore` library (models, logic, view model, EventKit store), `Glance` executable (AppKit + SwiftUI), `GlanceCoreTests`. Minimum macOS 14 (required for the full-access Reminders API).
- `scripts/build-app.sh` wraps the release binary into `build/Glance.app` with its Info.plist and signs it (ad-hoc by default, or an identity from `GLANCE_SIGN_IDENTITY`); `scripts/install.sh` copies it to `/Applications` and launches it.
- Not sandboxed (personal use; nothing to gain, and it keeps the Carbon hotkey and login item simple).
- No third-party dependencies.
