# Glance

A minimal floating to-do panel for macOS, backed by Apple Reminders.

Press **⌥ Space** anywhere to show it, type a task, press Return, press ⌥ Space again to tuck it
away into a little gecko that waits in the corner of your screen.
Tasks live in Apple Reminders, so they sync with your iPhone, Watch and Siri.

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
| Esc | Tuck into the gecko (or cancel an edit) |
| ⌘1…⌘9 | Switch tabs |
| ↑ ↓ | Move through tasks |
| Space | Check off |
| Return | Add (in the input) / edit (on a task) |
| ⌥ Return | Add exactly as typed, no date detection |
| ⌘⌫ | Delete |
| ⌘Z / ⇧⌘Z | Undo / redo |
| ⌘, | Settings |

Dates are understood in plain English: `gym tomorrow 6am`, `call bank 2pm`, `dentist fri`,
`party dec 12 3pm`, `laundry tonight`, `report eod`, `hike this weekend`, `stretch in 30 min`.
Put words in quotes to keep them as text: `watch "friday night lights"`.

Right-click a task to change its date, move it to another list or delete it.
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
