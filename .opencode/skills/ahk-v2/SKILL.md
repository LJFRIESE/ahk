---
name: AHK v2 (this repo)
description: Use when writing, changing, debugging or testing AutoHotkey v2 code in ~/git/ahk — hotkeys, MenuEngine menus, InputHook, Gui tooltips, mouse and keyboard hooks, window management. Covers the /validate check, hunting silent hangs, the SetTimer/ObjBindMethod rule, harness scripts, and MenuEngine's lifecycle rules.
---

# AHK v2 in `~/git/ahk`

Read this before touching anything that compiles: a hotkey, an import, a menu
tree, a Gui. Most entries below are failures that were hard to see the first
time, not style opinions.

## Layout

| Path | What |
| --- | --- |
| `master.ahk` | Only entry point. Directives, `#Include`s, F24 and `!+^Space`. |
| `Imports/*.ahk` | Modules. `MenuEngine.ahk` owns all menu input. |
| `Tasks/*.ahk` | Standalone scripts and regression harnesses; not included by master. |
| `.opencode/skills/ahk-v2/` | This skill. |

Engine: AutoHotkey **2.0.30** at
`C:\Users\LUCASFRI\AppData\Local\programs\AutoHotkey\v2\AutoHotkey64.exe`.
`/version` is not a switch there; read `VersionInfo.FileVersion` instead.

## Check, run, restart

```sh
# syntax only; exit 0 = clean.
MSYS2_ARG_CONV_EXCL='*' "C:/.../AutoHotkey64.exe" /validate "C:\Users\LUCASFRI\git\ahk\master.ahk"

# run a harness with errors on stdout, bounded in time. Never run master this way.
MSYS2_ARG_CONV_EXCL='*' timeout 20 "C:/.../AutoHotkey64.exe" /ErrorStdOut "C:\...\Tasks\x-test.ahk"

# restart the live script. A direct /restart blocks the shell; go through Start-Process.
powershell -NoProfile -Command "Start-Process 'C:\...\AutoHotkey64.exe' -ArgumentList '/restart','C:\Users\LUCASFRI\git\ahk\master.ahk'"
```

Without `MSYS2_ARG_CONV_EXCL='*'` MSYS2 rewrites a leading `/switch` into a
POSIX path, and AHK exits 2 with no message. A quoted `~` is not expanded by zsh.

`/validate` proves syntax and nothing else. It does not run the script, so a
clean check never means the change works.

## Debugging: pick the branch by symptom

**An error dialog, or `Error: (N) ...` text.** Rerun with `/ErrorStdOut` and
`timeout`. The `▶` line is the failing line. `(2)` is `ERROR_FILE_NOT_FOUND`,
thrown by things like `FileDelete` on a path that is not there.

**Nothing happens at all** — the hotkey never fires, the menu never opens.
Check in this order:

1. Is the running copy stale? AHK read the file when it started; `/restart`
   after every edit.
2. Is the `#HotIf` gate true *at that moment*? Gates are evaluated on each key
   event (budget: `#HotIfTimeout 250`), not once at load.
3. Is something else eating the key? An `InputHook` swallows everything while a
   menu is open. A `#HotIf` hotkey without `~` suppresses press *and* release;
   with `~` it passes through.
4. Is the hook installed? `A_TimeIdleMouse` and `GetKeyState(..., "P")` read 0
   unless `InstallMouseHook()` / `InstallKeybdHook()` has run.

**It hangs: no output, no error, the shell hits `timeout`, but timers still
run.** This is the expensive one, because it is not an exception and
`/ErrorStdOut` prints nothing. Do not guess — bisect with a trace:

```ahk
T(s) {
    f := FileOpen("C:\...\trace.log", "a")
    f.Write(A_TickCount " " s "`n")
    f.Close()
}
```

Put `T()` on both sides of every suspect call, run once, read the log to the
last line: that last line names the call that never returned. Then reproduce it
in a ten-line script with nothing else in it.

Known cause on 2.0.30 is `SetTimer` with a bare class-method reference (below).
A hung script can leave a live `AutoHotkey64.exe` behind; list them with
`Get-Process AutoHotkey64 | Select Id,MainWindowTitle` and kill by PID before
rerunning.

**A window titled after the script sits there, no stdout, `timeout` kills it.**
That is a modal dialog, not a hang. Two kinds bite here:

- A load error such as `Invalid hotkey` prints with `/ErrorStdOut` — but only if
  `/ErrorStdOut` comes *before* `/validate`. `AutoHotkey64.exe /validate x.ahk`
  alone opens a dialog and waits.
- A `#Warn` warning, e.g. `This local variable appears to never be assigned a
  value. Specifically: SnapActiveWindow`. `/ErrorStdOut` does not redirect it.
  It means the script called a function that is not included: a harness must
  include every file the module under test references, not just the module.
  Read the dialog text from a second script with `WinGetText("ahk_id " hwnd)`.

## Traps that cost real time here

### `SetTimer` and class methods

| Form | 2.0.30 |
| --- | --- |
| `SetTimer(C.M, 100)` — bare static-method Func | **hangs, no error** |
| `SetTimer("C.M", 100)` — dotted string | returns, **never fires** |
| `SetTimer(ObjBindMethod(C, "M"), 100)` | works |
| `SetTimer(() => C.M(), 100)` | works |

Always `ObjBindMethod`, and keep the bound object if the timer must be turned
off later:

```ahk
this._timer := ObjBindMethod(this, "Check")
SetTimer(this._timer, this.Interval)
; ...
SetTimer(this._timer, 0)
this._timer := 0
```

`InputGuard.Start()` / `InputGuard.Stop()` is the reference implementation.

### A hotkey thread can interrupt anything

Hotkey and timer threads preempt the current thread at almost any point. A
handler that runs while `Render()` is midway through `Gui()` / `Add()` /
`Show()` can destroy the Gui it is still building. `MenuEngine` guards this with
a `_rendering` flag and defers `Close()` by `SetTimer(..., -25)`. Do the same
before closing or hiding a Gui from a hotkey.

### `InputHook.Stop()` fires `OnEnd`

So clear the state the callback reads (`Active`) *before* `Stop()`, or `OnEnd`
re-enters `Close()`. Same shape as `MenuEngine.Close()`.

### Start the `InputHook` before building the Gui

A key pressed while the trigger is still held arrives during Gui creation.
`InputHook` first, `Render()` second, and assign `this.ih` before `ih.Start()` so
an immediate `OnChar` can still be shut down.

### `Gui.Show("AutoSize")` fits controls, not future text

A `Text` control keeps the size it was created with, so text assigned later is
clipped. `MenuEngine.Render()` destroys and rebuilds the Gui on every render.

### `FileDelete` throws when the file is missing

Guard with `FileExist(p)`, or truncate with `FileOpen(p, "w")` + `Close()`.

### Reserved names

`Log` and `log` are built-ins and cannot be used as a variable or function name.
`#Warn` turns a silent typo into a dialog or stderr line; keep it on in
`master.ahk`.

### Physical vs logical input

`A_TimeIdleMouse` only advances while the mouse hook is installed, and only for
*physical* input: `CenterMouse()`'s `MouseMove()` does not disturb it. That is
why the leader mouse watcher can poll it instead of comparing coordinates. The
keyboard equivalent is `A_TimeIdlePhysical`.

## MenuEngine rules

- One session at a time, tracked by `MenuEngine.Active` and `gActionMenuDepth`.
  A harness must declare `global gActionMenuDepth := 0` before `#Include`.
- `Open(node, opts)`, where `opts` may carry `id`, `timeout` (0 = never),
  `exitKeys`, `backKey`, `backName`, `footer`, `cancelOnMouse`.
- `timeout` is idle time restarted by each accepted key (`Touch()`), not a
  deadline; it exists only while `ih.Timeout` is set.
- Unrecognised keys are swallowed and keep the menu open. Children nest,
  Backspace pops, and an action closes the menu before it runs.
- Leader-only behaviour hangs off `cancelOnMouse`: the movement watcher, and the
  startup check that drops a menu the mouse beat to. Do not give the action menu
  that flag.
- Mouse Back/Forward are leader-only hotkeys in `Leader.ahk`, not tree entries.
  They call `GraceMouse()` so the press does not abort the menu it just used.
- `Abort()` is what non-navigation mouse input calls. Its hotkeys are `~`, so
  the click, wheel or movement still reaches the application.

## Harness recipe

Copy `templates/harness.ahk` to `Tasks/<name>-test.ahk`, add
`Tasks/<name>-test.log` to `.gitignore`, and run it with `/ErrorStdOut` plus
`timeout`. Rules:

- `#Include ..\Imports\Whatever.ahk` resolves relative to the harness in
  `Tasks\`.
- Include every file the module references, not just the module. A harness that
  includes `Leader.ahk` also needs `Functions.ahk` and `WindowManagement.ahk`,
  or the missing functions trigger a `#Warn` dialog that looks like a hang.
- Log to a file, never `MsgBox` or `ToolTip`; a dialog blocks a headless run.
- The template writes its log next to itself (harness path with `.log`), so the
  name always matches and never contains characters Windows rejects.
- Truncate the log at the top and `ExitApp()` at the end.
- Bound a hang with `SetTimer(() => (L("WATCHDOG"), ExitApp()), -N)`.
- Use a key `master.ahk` does not claim (`F23`, not `F24`) so the harness can run
  while the live script is up.
- The exit code is not the verdict. Assert on logged `PASS` / `FAIL` lines.

## Before calling it done

1. `/validate master.ahk` → exit 0.
2. Run every harness under `Tasks\`.
3. Restart master detached and confirm the process is up with the new code.
4. Update `README.md` when a key or behaviour changed, and the work log at
   `C:\Users\LUCASFRI\agents\ahk-menu-engine.md` (load the `agent-work-log`
   skill before writing it).
5. Commit. This repo has no compiled mirror; the working tree is what runs.
