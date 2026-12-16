# pocknix-ui

The UI host both Pocknix Tools and the Pocknix Store run on, driven by touch or by the handheld's
own controls. The apps hold no logic: every action is a CLI, and the app only starts it, shows
its progress and reads its result.

## Layout

```
pocknix-ui/
  PKGBUILD
  CMakeLists.txt
  pocknix-ui          /usr/bin wrapper: drops Steam's preload env, starts the host
  pocknix-job         /usr/lib/pocknix-ui/pocknix-job: pacman runs that outlive the app
  pocknix-pacman      /usr/lib/pocknix-ui/pocknix-pacman: pacman with progress lines added
  host/               the host (main.cpp), the C++ types Job and Host, and the pad reader
  qml/Pocknix/Ui/     the Pocknix.Ui QML module, compiled into the host
```

## Running an app

`pocknix-ui <app>` loads `/usr/share/pocknix-<app>/qml/Main.qml`; the app's package ships that
folder and stays `arch=any`. `pocknix-ui path/to/Main.qml` loads a file directly, for work on a
device. Steam tiles run `pocknix-ui <app>`: a tile's command is its identity in Steam, so it
never changes.

- Wayland in both sessions. Under gamescope the app runs fullscreen without decorations at the
  board's `POCKNIX_DESKTOP_SCALE` (the wrapper reads device.conf) and Plasma's 10pt font, so it
  reads the same in both sessions. `QT_SCALE_FACTOR` in the environment wins.
- An app is an `AppWindow` whose `TabPage` children are its pages, listed in a left rail with
  each page's `title` and `icon` (a `-symbolic` theme name: only those draw in the rail's tint).
- The window owns the confirm sheet: a page calls `app.ask({ title, text, confirmText, hold,
  danger, yes })` or `app.notice(title, text)`, and `app.toast(title, text)` for a success with
  nothing to read or act on (failures always get a notice). A page whose content rests on one
  status read shows a `LoadState` (spinner, or the error with Try again) until it lands. Paths and `key=value` parsing are in `Util`.
- Controls use Qt's Basic style, coloured from `Theme.qml` through the window palette. A reskin
  edits `Theme.qml` (and the components), never a CLI. Buttons are `Button` with a `kind`
  (`Button.Primary`, `Button.Danger`, else secondary), never a palette set at the call site.

## Pad and keys

Every app is usable without touching the screen; a new component keeps it that way.

- **Input.** The host reads every pad through SDL (evdev only, never grabbed, only while the
  app's window is active) and sends keys: d-pad and left stick = arrows, south = Select, east =
  Escape. Game mode hands it Steam's virtual pad, desktop mode the InputPlumber pad; Steam
  Input sends a Pocknix tile no keys. A keyboard does the same with arrows, Space (Right on the rail) and Escape.
- **Only unused keys navigate.** The host delivers each arrow, Select and Escape to the focused
  control first (a slider keeps Left/Right, a list Up/Down, a text field its caret); the rest
  move focus (`Nav`, run by `AppWindow`).
- **Layout = controls.** The rail is a list: Up/Down switch pages, Right or Select goes into the
  page. In a page Up/Down go to the nearest row, Left/Right stay in the row, Left at the edge or
  Escape goes back to the rail (on a slider, which keeps Left, only Escape). Escape on the rail
  does nothing. No wrap-around anywhere.
- **Focus is always somewhere.** On launch the rail; a page remembers its last control (by
  position too, so a reloaded list lands on its neighbour); a sheet takes focus, keeps it, and
  gives it back to what opened it; a control that vanishes or is disabled hands focus to the
  nearest one.
- **Sheets open on the safe choice:** `initialFocus`, else the Primary button, else the first
  that is not Danger. ConfirmSheet opens on Cancel; hold-to-confirm takes a held Select.
- **The ring.** A focusable control draws `FocusRing` (Theme's `focusRing`); it shows from the
  first key until the next tap, and that first arrow or Select only shows it. The rail has none:
  its current-page highlight already marks it.
- **The hint bar** (`HintBar`, every app, along the bottom) maps the d-pad and face buttons for
  where focus is: rail, page or the top sheet. Face buttons are drawn by position, never by
  letter (boards print different ones). A sheet states its east button in `backHint` ("" = it
  does nothing) and sizes itself from `areaHeight`, so it never covers the bar.
- **A new focusable component** takes Tab focus (`activeFocusOnTab`, or a Control's default),
  draws a `FocusRing`, and acts on Select as well as on a tap. A list is one control with a
  `currentIndex`. A control whose arrows cannot leave it (an editable SpinBox) is touch only
  (`focusPolicy: Qt.ClickFocus`) next to one that can.
- **Pick files with FolderSheet** (`nameFilters`), never Qt's dialogs: under gamescope they fall
  back to a desktop tree, and in desktop mode they are a portal window the pad cannot reach.

## The CLI contract

Every CLI an app calls follows these rules.

| Piece | Rule |
|---|---|
| Status | `<cli> status --json` prints one JSON object. It runs without root wherever pacman -Q or files suffice. No version field: an app and its CLIs ship in one package |
| Log | Every stdout and stderr line is shown in the app's log, as is |
| Progress | A stdout line `POCKNIX:{...}` is parsed, never shown. Keys: `phase`, `text`, `progress` (0 to 1; absent or null = unknown) |
| Exit code | 0 done, 1 error, 2 usage, 3 busy (Steam not ready, pacman db locked, a job already running), 4 no Steam account |
| Cancel | Closing stdin is the only cancel. A CLI that supports it restores its state on EOF; the app keeps stdin open only for jobs started with `input: true` |

**Root.** An app reaches root only as `pkexec /usr/bin/pocknix-<cli>`, and the host refuses any
other program. Each CLI's package ships its own `5x-pocknix-*.rules`: the sessions have no polkit
agent, so a program without a rule cannot run at all.

**pacman.** A root CLI never runs pacman as its own child. It calls
`/usr/lib/pocknix-ui/pocknix-job run <name> -- <command>...`, which starts the transient unit
`pocknix-job-<name>` under PID 1 and streams its log back. The command is usually the CLI
itself, re-entered to do the transaction, so a multi-step change finishes as a whole. Every
pacman transaction goes through `/usr/lib/pocknix-ui/pocknix-pacman`, which adds the progress
lines. The app closing (or Steam closing it) then ends only the stream; the transaction
finishes. `pocknix-job follow <name>` re-attaches without root, and `status --json` reports a
running job so a reopened app knows to.