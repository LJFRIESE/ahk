; F24 leader mode. The menu tree and input handling live in MenuEngine.

class Leader {
    static Timeout := 3
    static Opening := false
    ; Last typed leader action, so '.' can repeat it. Closures are session-only.
    static LastAction := 0
    static LastLabel := ""

    static Toggle() {
        if MenuEngine.Active && MenuEngine.Id = "Leader"
            MenuEngine.Close()
        else
            this.Open()
    }

    static Open() {
        MenuEngine.CancelOpen := false
        this.Opening := true
        try {
            MenuEngine.Open(this.Root(), {
                id: "Leader",
                timeout: this.Timeout,
                exitKeys: "{Esc}{vk87}",
                footer: "Backspace: back · F24/Esc: exit",
                cancelOnMouse: true,
                onAction: (entry, node) => this.Remember(entry)
            })
        } finally {
            this.Opening := false
            if MenuEngine.CancelOpen {
                MenuEngine.CancelOpen := false
                if MenuEngine.Active && MenuEngine.Id = "Leader"
                    MenuEngine.Close()
            }
        }
    }

    ; Called by MenuEngine just before a typed leader action runs. Pinnings,
    ; mouse cycling and '. ' itself are not tree actions and never land here.
    static Remember(entry) {
        this.LastAction := entry.action
        this.LastLabel := entry.label
    }

    static Repeat() {
        if !this.LastAction {
            ToolTip("Nothing to repeat yet")
            SetTimer(() => ToolTip(), -1500)
            return
        }
        if MenuEngine.Active && MenuEngine.Id = "Leader"
            MenuEngine.Close()
        this.LastAction.Call()
    }

    static RepeatLabel() {
        if !this.LastAction
            return "Repeat: (nothing yet)"
        label := this.LastLabel
        return "Repeat: " . (StrLen(label) > 48 ? SubStr(label, 1, 47) . "…" : label)
    }

    static Root() {
        return {
            label: "Leader",
            entries: [
                {label: "w: Window"},
                {key: "f", label: "Find", children: this.Find()},
                {key: "b", label: "Previous window", action: ActivatePreviousWindow},
                {key: "a", label: Pins.Label("a"), action: () => Pins.Activate("a")},
                {key: "r", label: Pins.Label("r"), action: () => Pins.Activate("r")},
                {key: "s", label: Pins.Label("s"), action: () => Pins.Activate("s")},
                {key: "t", label: Pins.Label("t"), action: () => Pins.Activate("t")},
                {label: ".: " . this.RepeatLabel()}
            ]
        }
    }

    ; Ctrl+<slot> while leader is open. Repaint the root so the new pin shows.
    static Pin(slot) {
        if !Pins.Assign(slot)
            return
        if MenuEngine.Active && MenuEngine.Id = "Leader"
            MenuEngine.Reload(this.Root())
    }

    static Window() {
        return {
            label: "Window",
            entries: [
                {key: "h", label: "Snap left", action: () => SnapActiveWindow(-1)},
                {key: "l", label: "Snap right", action: () => SnapActiveWindow(1)},
                {key: "k", label: "Snap top", action: () => SnapActiveWindow(-1, "vertical")},
                {key: "j", label: "Snap bottom", action: () => SnapActiveWindow(1, "vertical")},
                {key: "f", label: "Fill monitor", action: MaximizeActiveWindow},
                {key: "c", label: "Close window", action: CloseActiveWindow},
                {key: "b", label: "Previous window", action: ActivatePreviousWindow},
                {key: "p", label: "Next window", action: ActivateNextWindow},
                {key: "<", label: "Move to previous monitor", action: () => MoveActiveWindowToMonitor(-1)},
                {key: ">", label: "Move to next monitor", action: () => MoveActiveWindowToMonitor(1)},
                {key: "o", label: "Minimize other windows", action: MinimizeOtherWindows},
                {key: "d", label: "Monitor info", action: GetMonitorInfo}
            ]
        }
    }

    static Find() {
        return {
            label: "Find",
            entries: [
                {key: "f", label: "Files (~)", action: () => RunFind()},
                {key: "g", label: "Git repos", action: () => RunFind("~/git")},
                {key: "p", label: "Projects", action: () => RunFind("~/agent_projects")},
                {key: "a", label: "Ad hoc reports", action: () => RunFind("/m/REPORTS/AD HOC")},
                {key: "r", label: "Recent files", action: () => RunFind("/c/Users/" . A_UserName . "/AppData/Roaming/Microsoft/Windows/Recent")}
            ]
        }
    }
}

#HotIf MenuEngine.Active && MenuEngine.Id = "Leader"
	$w::MenuEngine.Push(Leader.Window())
	; Pin the active window to a slot; plain a/r/s/t activate the slot.
	^a::Leader.Pin("a")
	^r::Leader.Pin("r")
	^s::Leader.Pin("s")
	^t::Leader.Pin("t")
	; Repeat the last typed leader action, from any depth.
	.::Leader.Repeat()
#HotIf

; During startup, consume a back/forward press, switch once and abort the menu
; before it appears. After the menu is open, keep it open for repeat presses.
#HotIf (MenuEngine.Active && MenuEngine.Id = "Leader") || Leader.Opening
	; Other mouse input ends leader. The tilde lets the click, wheel or
	; movement reach the application instead of being swallowed.
	~LButton::MenuEngine.Abort()
	~RButton::MenuEngine.Abort()
	~MButton::MenuEngine.Abort()
	~WheelUp::MenuEngine.Abort()
	~WheelDown::MenuEngine.Abort()
	~WheelLeft::MenuEngine.Abort()
	~WheelRight::MenuEngine.Abort()

	XButton1:: {
		MenuEngine.GraceMouse()
		opening := Leader.Opening
		if opening
			MenuEngine.CancelOpen := true
		ActivatePreviousWindow()
		if !opening
			MenuEngine.Touch()
	}

	XButton2:: {
		MenuEngine.GraceMouse()
		opening := Leader.Opening
		if opening
			MenuEngine.CancelOpen := true
		ActivateNextWindow()
		if !opening
			MenuEngine.Touch()
	}
#HotIf
