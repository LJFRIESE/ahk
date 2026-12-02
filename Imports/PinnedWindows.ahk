; Pinned windows for the F24 leader menu.
;
; Four slots, one per leader key: a, r, s and t. Ctrl+<slot> pins the active
; window, <slot> activates the pin. A window occupies at most one slot, and
; pinning it again unpins it.
;
; Pins survive a script reload: each slot stores the window handle and the
; process name in %APPDATA%\ahk\pins.ini. Windows recycles handles, so a slot
; whose handle now belongs to another process is dropped instead of activating
; a stranger.

class Pins {
    static Slots := Map()          ; slot -> {hwnd, exe}
    static Keys := ["a", "r", "s", "t"]
    static Ini := A_AppData . "\ahk\pins.ini"
    static Loaded := false

    ; Pin the active window (or an explicit hwnd, for tests). Returns false
    ; when the window cannot be pinned.
    static Assign(slot, hwnd := 0) {
        this.Load()
        if !hwnd
            hwnd := WinGetID("A")
        if !hwnd || !IsTrackableWindow(hwnd) {
            this.Notice("Cannot pin this window")
            return false
        }

        ; Ctrl+<slot> on the window already in that slot unpins it.
        if this.Slots.Has(slot) && this.Slots[slot].hwnd = hwnd {
            this.Slots.Delete(slot)
            this.Save()
            return true
        }

        ; A window lives in one slot only; pinning it elsewhere moves it.
        for key, pin in this.Slots.Clone() {
            if (pin.hwnd = hwnd)
                this.Slots.Delete(key)
        }

        exe := ""
        try exe := WinGetProcessName("ahk_id " hwnd)
        this.Slots[slot] := {hwnd: hwnd, exe: exe}
        this.Save()
        return true
    }

    ; Activate a pinned window. A slot whose window is gone is cleared.
    static Activate(slot) {
        this.Load()
        if !this.Slots.Has(slot) {
            this.Notice("No window pinned to " slot)
            return false
        }

        pin := this.Slots[slot]
        if !this.IsAlive(pin.hwnd, pin.exe) {
            this.Slots.Delete(slot)
            this.Save()
            this.Notice("Pinned window is gone (" slot ")")
            return false
        }

        try
            WinActivate("ahk_id " pin.hwnd)
        catch {
            this.Notice("Could not activate the window pinned to " slot)
            return false
        }
        CenterMouse()
        return true
    }

    ; Text for the leader tooltip: the live window title, "(empty)" or "(gone)".
    static Label(slot) {
        this.Load()
        if !this.Slots.Has(slot)
            return "(empty)"
        pin := this.Slots[slot]
        if !this.IsAlive(pin.hwnd, pin.exe)
            return "(gone)"

        title := ""
        try title := WinGetTitle("ahk_id " pin.hwnd)
        if (title = "")
            title := pin.exe
        return StrLen(title) > 48 ? SubStr(title, 1, 47) . "…" : title
    }

    static IsAlive(hwnd, exe := "") {
        if !hwnd || !DllCall("IsWindow", "ptr", hwnd)
            return false
        if (exe = "")
            return true
        try
            return WinGetProcessName("ahk_id " hwnd) = exe
        catch
            return false
    }

    ; Read the ini once per session and drop slots that no longer name their
    ; window. IniRead and IniDelete are safe when the file does not exist.
    static Load() {
        if this.Loaded
            return
        this.Loaded := true
        for slot in this.Keys {
            hwnd := Integer(IniRead(this.Ini, slot, "hwnd", 0))
            if !hwnd
                continue
            exe := IniRead(this.Ini, slot, "exe", "")
            if this.IsAlive(hwnd, exe)
                this.Slots[slot] := {hwnd: hwnd, exe: exe}
            else
                IniDelete(this.Ini, slot)
        }
    }

    static Save() {
        dir := A_AppData . "\ahk"
        if !DirExist(dir)
            DirCreate(dir)
        for slot in this.Keys {
            if this.Slots.Has(slot) {
                IniWrite(this.Slots[slot].hwnd, this.Ini, slot, "hwnd")
                IniWrite(this.Slots[slot].exe, this.Ini, slot, "exe")
            } else {
                IniDelete(this.Ini, slot)
            }
        }
    }

    ; Short message that does not depend on the leader tooltip: actions run
    ; after the menu has already closed.
    static Notice(text) {
        ToolTip(text)
        SetTimer(() => ToolTip(), -1500)
    }
}
