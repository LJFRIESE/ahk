#Requires AutoHotkey v2.0

; Standalone harness for the leader's pinned-window slots.
; Not included by master.ahk. Run bounded and read the log:
;   AutoHotkey64.exe /ErrorStdOut Tasks\pins-test.ahk
;
; Uses its own ini so it never touches %APPDATA%\ahk\pins.ini, and a real
; Notepad window so hwnd/process checks run for real.

logPath := RegExReplace(A_ScriptFullPath, "\.ahk$", ".log")

L(s) {
    f := FileOpen(logPath, "a")
    f.Write(s . "`n")
    f.Close()
}

f := FileOpen(logPath, "w")
f.Close()

SetTimer(() => (L("WATCHDOG"), ExitApp()), -15000)

#Include ..\Imports\Functions.ahk
#Include ..\Imports\PinnedWindows.ahk

results := []

iniPath := A_ScriptDir . "\pins-test.ini"
if FileExist(iniPath)
    FileDelete(iniPath)
Pins.Ini := iniPath

pid := Run("notepad.exe")
hwnd := WinWait("ahk_class Notepad", , 5)
if !hwnd {
    L("FAIL  could not start Notepad")
    ExitApp()
}

; --- assignment -----------------------------------------------------------
results.Push(["assign notepad to a", Pins.Assign("a", hwnd) && Pins.Slots.Has("a")])

title := Pins.Label("a")
results.Push(["label shows the title", title != "" && title != "(empty)" && title != "(gone)"])

results.Push(["pin moves to r", Pins.Assign("r", hwnd) && !Pins.Slots.Has("a") && Pins.Slots.Has("r")])

results.Push(["same slot again unpins", Pins.Assign("r", hwnd) && !Pins.Slots.Has("r")])

results.Push(["re-pin to a", Pins.Assign("a", hwnd) && Pins.Slots.Has("a")])

results.Push(["ini written", IniRead(iniPath, "a", "hwnd", 0) = hwnd])

; --- reload ---------------------------------------------------------------
Pins.Slots := Map()
Pins.Loaded := false
Pins.Load()
results.Push(["slot survives reload", Pins.Slots.Has("a") && Pins.Slots["a"].hwnd = hwnd])

; A slot whose exe no longer matches is dropped on load.
IniWrite(hwnd, iniPath, "s", "hwnd")
IniWrite("definitely-not-notepad.exe", iniPath, "s", "exe")
Pins.Loaded := false
Pins.Load()
results.Push(["mismatched exe dropped", !Pins.Slots.Has("s")])

; --- refusals -------------------------------------------------------------
results.Push(["bogus hwnd refused", !Pins.Assign("t", 0x12345678) && !Pins.Slots.Has("t")])
results.Push(["empty slot refuses activation", !Pins.Activate("t")])

; --- activation and stale cleanup ----------------------------------------
results.Push(["activate pinned window", Pins.Activate("a")])

ProcessClose(pid)
WinWaitClose("ahk_id " hwnd, , 5)
results.Push(["dead slot labels gone", Pins.Label("a") = "(gone)"])
results.Push(["dead slot refuses activation", !Pins.Activate("a") && !Pins.Slots.Has("a")])
results.Push(["dead slot removed from ini", IniRead(iniPath, "a", "hwnd", 0) = 0])

if FileExist(iniPath)
    FileDelete(iniPath)

ok := true
for r in results {
    L((r[2] ? "PASS " : "FAIL ") . r[1])
    ok := ok && r[2]
}
L((ok ? "PASS" : "FAIL") . "  all checks")
ExitApp()
