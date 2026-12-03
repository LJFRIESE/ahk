#Requires AutoHotkey v2.0

; Standalone harness for the leader's '.' repeat.
; Not included by master.ahk. Run bounded and read the log:
;   AutoHotkey64.exe /ErrorStdOut Tasks\repeat-test.ahk
;
; Runs serially: another harness's InputHook would swallow the probe keys.

global gActionMenuDepth := 0

logPath := RegExReplace(A_ScriptFullPath, "\.ahk$", ".log")

L(s) {
    f := FileOpen(logPath, "a")
    f.Write(s . "`n")
    f.Close()
}
f := FileOpen(logPath, "w")
f.Close()

SetTimer(() => (L("WATCHDOG"), ExitApp()), -10000)

#Include ..\Imports\Functions.ahk
#Include ..\Imports\WindowManagement.ahk
#Include ..\Imports\PinnedWindows.ahk
#Include ..\Imports\MenuEngine.ahk
#Include ..\Imports\Leader.ahk

global Ran := Map("x", 0, "y", 0)

results := []

Leaf := {
    label: "Leaf",
    entries: [
        {key: "x", label: "Do x", action: () => Ran["x"] += 1},
        {key: "c", label: "Open child", children: {
            label: "Child",
            entries: [{key: "y", label: "Do y", action: () => Ran["y"] += 1}]
        }}
    ]
}

Opener() {
    MenuEngine.Open(Leaf, {
        id: "Leader",
        timeout: 0,
        onAction: (entry, node) => Leader.Remember(entry)
    })
}

; --- typing records the action -------------------------------------------
Opener()
MenuEngine.OnChar(0, "x")
results.Push(["typed action runs", Ran["x"] = 1])
results.Push(["action recorded", Leader.LastLabel = "Do x"])
results.Push(["menu closed after action", !MenuEngine.Active])
results.Push(["label describes repeat", Leader.RepeatLabel() = "Repeat: Do x"])

; --- nested entry records, navigation does not ----------------------------
Opener()
MenuEngine.OnChar(0, "c")
results.Push(["child opened without recording", MenuEngine.Active && Leader.LastLabel = "Do x"])
MenuEngine.OnChar(0, "y")
results.Push(["nested action recorded", Ran["y"] = 1 && Leader.LastLabel = "Do y"])

; --- unknown key records nothing ------------------------------------------
Opener()
MenuEngine.OnChar(0, "q")
results.Push(["unknown key keeps menu", MenuEngine.Active])
results.Push(["unknown key records nothing", Leader.LastLabel = "Do y"])
MenuEngine.Close()

; --- repeat reruns the last typed action ----------------------------------
Opener()
results.Push(["repeat closes menu", (Leader.Repeat(), !MenuEngine.Active)])
results.Push(["repeat reruns action", Ran["y"] = 2])
results.Push(["repeat target unchanged", Leader.RepeatLabel() = "Repeat: Do y"])

; --- repeating with no target is a no-op ----------------------------------
Leader.LastAction := 0
Leader.LastLabel := ""
Opener()
Leader.Repeat()
results.Push(["no target keeps menu", MenuEngine.Active])
results.Push(["no target label", Leader.RepeatLabel() = "Repeat: (nothing yet)"])
MenuEngine.Close()

ok := true
for r in results {
    L((r[2] ? "PASS " : "FAIL ") . r[1])
    ok := ok && r[2]
}
L((ok ? "PASS" : "FAIL") . "  all checks")
ExitApp()
