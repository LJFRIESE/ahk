#Requires AutoHotkey v2.0

; Regression check for leader mouse-abort in MenuEngine.
; Not part of master.ahk; run directly:
;   AutoHotkey64.exe /ErrorStdOut Tasks\menu-mouse-abort-test.ahk
;
; The real A_TimeIdleMouse is hardware-driven, so the watcher is driven
; directly here with a controlled _mouseTick instead of moving the mouse.

global gActionMenuDepth := 0
logPath := A_ScriptDir . "\menu-mouse-abort-test.log"

L(s) {
    f := FileOpen(logPath, "a")
    f.Write(s . "`n")
    f.Close()
}

f := FileOpen(logPath, "w")
f.Close()
SetTimer(() => (L("WATCHDOG"), ExitApp()), -8000)

#Include ..\Imports\MenuEngine.ahk

node := {label: "Test", entries: [{key: "x", label: "Noop", action: (*) => 0}]}
results := []

OpenTest(id) {
    MenuEngine.Open(node, {id: id, timeout: 0, cancelOnMouse: true, footer: "test"})
}

; 1. The watcher starts with the leader menu and a quiet menu survives a tick.
OpenTest("T1")
started := !!MenuEngine._mouseWatch
MenuEngine._mouseTick := A_TickCount - A_TimeIdleMouse
MenuEngine.WatchMouse()
Sleep(60)
results.Push(["quiet menu stays open", started && MenuEngine.Active])
MenuEngine.Close()

; 2. Mouse input newer than the open tick closes it.
OpenTest("T2")
MenuEngine._mouseTick := A_TickCount - A_TimeIdleMouse - 100
MenuEngine.WatchMouse()
Sleep(60)
results.Push(["input after open closes", !MenuEngine.Active && !MenuEngine._mouseWatch])

; 3. Grace absorbs Back/Forward, later movement still closes.
OpenTest("T3")
MenuEngine.GraceMouse()
MenuEngine._mouseTick := A_TickCount - A_TimeIdleMouse - 100
MenuEngine.WatchMouse()
Sleep(60)
absorbed := MenuEngine.Active
Sleep(150)
afterGrace := MenuEngine.Active
results.Push(["grace absorbs press", absorbed && afterGrace])
MenuEngine._mouseTick := A_TickCount - A_TimeIdleMouse - 100
MenuEngine.WatchMouse()
Sleep(60)
results.Push(["movement after grace closes", !MenuEngine.Active])

; 4. A menu without cancelOnMouse never starts the watcher.
MenuEngine.Open(node, {id: "T4", timeout: 0})
plainTimer := !!MenuEngine._mouseWatch
plainActive := !!MenuEngine.Active
MenuEngine.Close()
results.Push(["plain menu has no watcher", plainActive && !plainTimer])

; 5. Abort closes a fully open menu.
OpenTest("T5")
MenuEngine.Abort()
Sleep(60)
results.Push(["explicit abort closes", !MenuEngine.Active])

ok := true
for r in results {
    L((r[2] ? "PASS " : "FAIL ") . r[1])
    ok := ok && r[2]
}
L((ok ? "PASS" : "FAIL") . "  all checks")
ExitApp()
