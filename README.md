# Glance

A minimal floating to-do panel for macOS, backed by Apple Reminders.

Press **⌥ Space** anywhere to show it, type a task, press Return, press ⌥ Space again to tuck it
away into a little gecko that waits in the corner of your screen.
Tasks live in Apple Reminders, so they sync with your iPhone, Watch and Siri.

<p align="center">
  <img src="docs/images/today.jpg" width="49%" alt="The Glance panel showing today's tasks, a progress ring and tabs">
  <img src="docs/images/upcoming-dark.jpg" width="49%" alt="The Upcoming tab in dark mode, grouped by day, with a link peek open">
</p>

<p align="center">
  <img src="docs/images/quick-add.jpg" width="49%" alt="Typing 'essay outline #college !! friday 5pm' shows date, list and priority chips">
  <img src="docs/images/reschedule.jpg" width="49%" alt="The reschedule strip with six options under a task">
</p>

<p align="center">
  <img src="docs/images/gecko.jpg" width="70%" alt="The gecko the panel tucks into, showing '4 left today, 1 overdue' on hover">
</p>

- **Today at a glance:** overdue first, then by time, with a ring that fills as you finish.
- **Upcoming:** the next 7 days, grouped by day, in light or dark mode.
- **Quick add:** `#college` files a task, `!!` ranks it and `friday 5pm` dates it. You see the result before you press Return.
- **Reschedule in one key:** press D, then 1–6.
- **The gecko:** tuck the panel away and a gecko waits in the corner. Hover it to see what's left today.

## Install

Requires macOS 14 or later and Xcode (for the Swift toolchain).

```bash
./scripts/install.sh
```

This builds `Glance.app`, copies it to `/Applications` and opens it. Allow Reminders access when asked.

To avoid macOS asking for Reminders access again after each rebuild, sign with your development
identity: `GLANCE_SIGN_IDENTITY="Apple Development: you@example.com (TEAMID)" ./scripts/install.sh`
(list identities with `security find-identity -v -p codesigning`).

## Using it

| Key | Action |
|---|---|
| ⌥ Space | Open / focus / tuck into the gecko |
| Esc | Close whatever is open (reschedule, notes, edit, typed text), then tuck into the gecko |
| ⌘M | Tuck into the gecko |
| ⌘1…⌘9 | Switch tabs |
| ↑ ↓ | Move through tasks |
| Space | Check off (or uncheck in Done today) |
| Return | Add (in the input) / edit (on a task) |
| ⌥ Return | Add without date detection |
| D | Reschedule the selected task; then 1–6, or arrows and Return |
| → / ← | Show / hide a task's notes and link |
| Tab | Complete a `#list` name |
| ⌘⌫ | Delete |
| ⌘Z / ⇧⌘Z | Undo / redo |
| ⌘, | Settings |

Dates are understood in plain English: `gym tomorrow 6am`, `call bank 2pm`, `dentist fri`,
`party dec 12 3pm`, `laundry tonight`, `report eod`, `hike this weekend`, `stretch in 30 min`.
Put words in quotes to keep them as text: `watch "friday night lights"`.

Two more things you can type, in the add field or when editing a task:

- `#list` files the task in a list: `essay #college`. The name can be shortened (`#col`) and
  spaces are dropped (`#longterm`). Tab completes it.
- `!`, `!!` or `!!!` sets low, medium or high priority, the same priority Reminders uses.

Tags under the field show the date, list and priority the task will get before you press Return.

**Tabs.** Today shows everything due today or overdue. Upcoming shows the next 7 days, grouped
by day (turn it off in Settings). Any Reminders list can have its own tab.

**Rescheduling.** Press D or click the clock on a task for: in an hour, this evening, tomorrow,
this weekend, next week, or a date picker. Tomorrow and next week keep the task's time.

**Progress.** The ring at the top fills as you finish today's tasks. Checked tasks collapse into
Done today at the bottom of the list, where you can uncheck them.

**Notes.** Tasks with notes or a link from Reminders show a small icon. Press → or click it to read
them. They are read-only here.

After a move, delete or reschedule, a message at the bottom offers Undo. If Reminders refuses a
change, the message says so and offers Retry.

Right-click a task for the same actions plus priority and Move to.
In Settings, tick which Reminders lists get their own tab and drag to reorder them.

### The gecko

When you tuck the panel away it shrinks into a small gecko at the panel's top-right corner.
Hover it to see how many tasks are left today; a red dot means something is overdue.
Click it (or press ⌥ Space) to open the panel again. Drag it anywhere: the panel opens from
wherever the gecko sits. To hide the gecko completely, right-click the menu bar icon and
choose **Hide Gecko**.

## Development

```bash
swift test               # unit tests
./scripts/build-app.sh   # build build/Glance.app
```

Design: `docs/specs/2026-12-08-glance-design.md`.

## License

MIT — see [LICENSE](LICENSE).
