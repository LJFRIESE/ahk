#Requires AutoHotkey v2.0

; Standalone harness template. Copy to Tasks\<name>-test.ahk and adapt.
;
; Not included by master.ahk. Run it bounded, and read the log rather than the
; exit code (the log is the harness path with .log instead of .ahk):
;   MSYS2_ARG_CONV_EXCL='*' timeout 20 "<ahk>\AutoHotkey64.exe" \
;       /ErrorStdOut "C:\Users\LUCASFRI\git\ahk\Tasks\<name>-test.ahk"
;   cat Tasks/<name>-test.log
;
; Why it is shaped this way: MsgBox and ToolTip block a headless run, a hang
; produces no output at all, and master.ahk is already listening for F24.

; MenuEngine reads this global; declare it before the #Include below.
global gActionMenuDepth := 0

logPath := RegExReplace(A_ScriptFullPath, "\.ahk$", ".log")

L(s) {
    f := FileOpen(logPath, "a")
    f.Write(s . "`n")
    f.Close()
}

; Truncate instead of FileDelete: deleting a missing file throws.
f := FileOpen(logPath, "w")
f.Close()

; A hang still ends, and says so in the log.
SetTimer(() => (L("WATCHDOG"), ExitApp()), -8000)

#Include ..\Imports\MenuEngine.ahk

results := []

; --- checks ---------------------------------------------------------------
; Setup, act, assert. Each assertion is a [name, boolean] pair.

; node := {label: "T", entries: [{key: "x", label: "X"}]}
; MenuEngine.Open(node, {id: "T", timeout: 0})
; results.Push(["menu opens", MenuEngine.Active])
; MenuEngine.Close()

results.Push(["replace me", true])

; -------------------------------------------------------------------------

ok := true
for r in results {
    L((r[2] ? "PASS " : "FAIL ") . r[1])
    ok := ok && r[2]
}
L((ok ? "PASS" : "FAIL") . "  all checks")
ExitApp()
