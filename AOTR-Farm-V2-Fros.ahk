#Requires AutoHotkey v2.0
#SingleInstance Force
FileEncoding "UTF-8"
SetWorkingDir A_ScriptDir
CoordMode "Mouse", "Screen"
SendMode "Input"

; ============================================================================
;  AOTR Farm - input-only macro for Attack on Titan Revolution
;
;  It only presses keys, moves/clicks the mouse and reads screen colours.
;  Nothing is injected into Roblox.
;
;  Setup : Roblox FULLSCREEN at 1920x1080. Close InformaalTask first.
;  Start : go to a "Mission Completed / Failed" screen (or be in a mission),
;          then press F8.
;
;  F8 = start   F6 = pause / resume   F7 = stop   F9 = show what it sees
;  F10 = settings window (saved to AOTR-Farm-V2-Fros.ini, overrides the defaults below)
; ============================================================================

; ------------------------- DEFAULT SETTINGS ---------------------------------
COMBAT_FILE        := "AOTR-Fight-V2-Fros.txt" ; your V2 fight recording (copy of test.txt)
COMBAT_ANCHOR_MS   := 21000                ; time in COMBAT_FILE when the ability bar appeared
REJOIN_MODE        := "smart"              ; "smart" = screen detection, "recording" = replay REJOIN_FILE
REJOIN_FILE        := "COLO FAILSAFE.txt"  ; your recorded leave + rejoin + mission select
PLACE_ID           := "13379208636"        ; Attack on Titan Revolution - used to launch the game directly
REJOIN_EVERY       := 15                   ; safety rejoin after this many missions (0 = only when stuck)
MAX_REJOIN_TRIES   := 3                    ; stop after this many rejoins in a row that don't reach a mission
RETRY_X            := 1166                 ; Retry button on the results screen
RETRY_Y            := 846
LOAD_TIMEOUT_MS    := 60000                ; after Retry, the ability bar must show within this
REJOIN_TIMEOUT_MS  := 180000               ; a whole rejoin must reach the ability bar within this
MISSION_TIMEOUT_MS := 90000                ; a game longer than this = stuck, so it rejoins (90 s = 1:30)
CHECK_EVERY_MS     := 250                  ; how often to look at the screen during a fight
OVERTIME_KEYS      := ""                   ; keys to tap if the fight recording ends first, e.g. "3,1,2"
OVERTIME_EVERY_MS  := 1500
WEBHOOK            := ""                   ; optional Discord webhook URL for status pings
WEBHOOK_EVERY      := 5                    ; ping every N missions (problems always ping)
WEBHOOK_PICTURE    := true                 ; attach a screenshot of the results screen to Discord messages
MOD_TARGETS        := "NIGHTMARE, ODDBALL, INJURY PRONE, CHRONIC INJURIES, FOG"  ; smart rejoin ticks these if empty
STUCK_MS           := 60000                ; smart rejoin: same screen this long = restart Roblox
; ----------------------------------------------------------------------------
INI_FILE := A_ScriptDir "\AOTR-Farm-V2-Fros.ini"
LoadSettings()

#Include AOTR-Screens.ahk

; Where the smart rejoin clicks on each screen (1920x1080, from your recording).
BTN := {slotA: [625, 690], titlePlay: [967, 608], lobbyTile: [804, 545], lobbyPlay: [1620, 879]
      , missions: [416, 659], outskirts: [1306, 677], create: [973, 865], modifiers: [973, 865]
      , back: [944, 866], start: [1119, 860], modScroll: [739, 794]}
MOD_BOX_X := 623        ; x of the modifier tick boxes
MOD_ROW_MIN := 500      ; a box is fully visible (clickable) between these y values
MOD_ROW_MAX := 808

; ---------------------------- DETECTION -------------------------------------
; Points tuned on 1920x1080 frames from your recording.
PTS_HUD    := Grid([740, 820, 1100, 1180], Range(960, 1000, 5))  ; ability slot borders
PTS_LEAVE  := Grid(Range(680, 825, 15), [832, 846, 858])         ; LEAVE button
PTS_MOD    := Grid(Range(885, 1035, 15), [832, 846, 858])        ; MODIFIERS button
PTS_RETRY  := Grid(Range(1090, 1240, 15), [832, 846, 858])       ; RETRY button
PTS_BORDER := Grid([574, 576], Range(300, 800, 25))              ; results panel left border
PTS_TITLE  := Grid(Range(695, 760, 5), Range(225, 260, 5))       ; "MI" of "MISSION COMPLETED"

IsGold(r, g, b) => r > 140 && g > 100 && b < 130 && r - b > 70
IsButton(r, g, b) => r > 200 && g > 150 && r - b > 50

Detect(grab := true) {
    if grab
        Cap.Grab()
    s := {}
    s.hud    := Frac(PTS_HUD, IsGold)
    s.leave  := Frac(PTS_LEAVE, IsButton)
    s.mod    := Frac(PTS_MOD, IsButton)
    s.retry  := Frac(PTS_RETRY, IsButton)
    s.border := Frac(PTS_BORDER, IsGold)
    s.title  := Frac(PTS_TITLE, IsGold)
    s.results := s.leave >= 0.6 && s.mod >= 0.6 && s.border >= 0.6
    s.win := s.results && s.title >= 0.08
    s.state := s.results ? "results" : (s.hud >= 0.5 ? "mission" : "other")
    return s
}

Frac(pts, fn) {
    n := 0
    for p in pts {
        c := Cap.Pixel(p[1], p[2])
        if fn((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF)
            n++
    }
    return n / pts.Length
}

Range(a, b, step) {
    out := []
    i := a
    while i <= b {
        out.Push(i)
        i += step
    }
    return out
}

Grid(xs, ys) {
    out := []
    for x in xs
        for y in ys
            out.Push([x, y])
    return out
}

; Fast screen capture: one BitBlt per check instead of hundreds of PixelGetColor calls.
class Cap {
    static w := 0
    static h := 0
    static hdc := 0
    static bits := 0
    static ready := false

    static Init(w := 0, h := 0) {
        if this.ready
            return
        this.w := w ? w : A_ScreenWidth
        this.h := h ? h : A_ScreenHeight
        bi := Buffer(40, 0)
        NumPut("UInt", 40, bi, 0)
        NumPut("Int", this.w, bi, 4)
        NumPut("Int", -this.h, bi, 8)
        NumPut("UShort", 1, bi, 12)
        NumPut("UShort", 32, bi, 14)
        this.hdc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
        pBits := 0
        hbm := DllCall("CreateDIBSection", "Ptr", this.hdc, "Ptr", bi, "UInt", 0, "Ptr*", &pBits, "Ptr", 0, "UInt", 0, "Ptr")
        DllCall("SelectObject", "Ptr", this.hdc, "Ptr", hbm)
        this.bits := pBits
        this.ready := true
    }

    static Grab() {
        this.Init()
        sdc := DllCall("GetDC", "Ptr", 0, "Ptr")
        DllCall("BitBlt", "Ptr", this.hdc, "Int", 0, "Int", 0, "Int", this.w, "Int", this.h
            , "Ptr", sdc, "Int", 0, "Int", 0, "UInt", 0x00CC0020)
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", sdc)
    }

    ; Test helper: draw an image file into the capture buffer instead of the screen.
    static LoadFile(path) {
        static token := 0
        this.Init(1920, 1080)
        if !token {
            DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
            si := Buffer(24, 0)
            NumPut("UInt", 1, si)
            DllCall("gdiplus\GdiplusStartup", "UPtr*", &token, "Ptr", si, "Ptr", 0)
        }
        pBmp := 0
        pG := 0
        DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", path, "Ptr*", &pBmp)
        DllCall("gdiplus\GdipCreateFromHDC", "Ptr", this.hdc, "Ptr*", &pG)
        DllCall("gdiplus\GdipDrawImageRectI", "Ptr", pG, "Ptr", pBmp, "Int", 0, "Int", 0, "Int", 1920, "Int", 1080)
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pG)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
    }

    ; Save the last grabbed screen as a PNG (for the debug folder).
    static SavePng(path) {
        static token := 0
        if !token {
            DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
            si := Buffer(24, 0)
            NumPut("UInt", 1, si)
            DllCall("gdiplus\GdiplusStartup", "UPtr*", &token, "Ptr", si, "Ptr", 0)
        }
        pBmp := 0
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", this.w, "Int", this.h, "Int", this.w * 4
            , "Int", 0x22009, "Ptr", this.bits, "Ptr*", &pBmp)
        clsid := Buffer(16)
        ; .jpg -> JPEG encoder (small, for Discord), anything else -> PNG
        enc := RegExMatch(path, "i)\.jpe?g$") ? "{557CF401-1A04-11D3-9A73-0000F81EF32E}" : "{557CF406-1A04-11D3-9A73-0000F81EF32E}"
        DllCall("ole32\CLSIDFromString", "WStr", enc, "Ptr", clsid)
        r := DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pBmp, "WStr", path, "Ptr", clsid, "Ptr", 0)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
        return r = 0
    }

    static Pixel(x, y) => NumGet(this.bits, (y * this.w + x) * 4, "UInt")
}

; ------------------------- SMART REJOIN: SCREENS ----------------------------
; Which screen is showing? Menu fingerprints first, then the results/mission checks.
; Returns {name, scores} where name is one of the SCREENS keys, "results", "mission" or "unknown".
Classify(grab := true) {
    if grab
        Cap.Grab()
    best := ""
    bestM := -1
    scores := Map()
    for name, s in SCREENS {
        v := ScreenScore(s)
        scores[name] := v
        if (v >= s.thr && v - s.thr > bestM) {
            best := name
            bestM := v - s.thr
        }
    }
    if best = "" {
        d := Detect(false)
        best := d.state = "other" ? "unknown" : d.state
    }
    return {name: best, scores: scores}
}

ScreenScore(s) {
    n := 0
    tol := s.tol
    for p in s.pts {
        c := Cap.Pixel(p[1], p[2])
        r := p[3]
        if (Abs(((c >> 16) & 0xFF) - ((r >> 16) & 0xFF)) <= tol
         && Abs(((c >> 8) & 0xFF) - ((r >> 8) & 0xFF)) <= tol
         && Abs((c & 0xFF) - (r & 0xFF)) <= tol)
            n++
    }
    return n / s.pts.Length
}

; Find a modifier's label in the list. Returns the y of its tick box centre, or 0.
FindModLabel(pts, yFrom := 470, yTo := 860) {
    best := 0, bestY := 0
    y := yFrom
    while (y <= yTo) {
        hit := 0
        for p in pts {
            c := Cap.Pixel(MOD_BOX_X + p[1], y + p[2])
            s := ((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF)
            if (p[3] ? s > 200 : s < 150)
                hit++
        }
        if (hit / pts.Length > best) {
            best := hit / pts.Length
            bestY := y
        }
        y++
    }
    return best >= 0.88 ? bestY : 0
}

; A ticked box has a light check mark (about 22% of its inside is bright); an empty one is dark.
IsTicked(cy) {
    n := 0, tot := 0
    y := cy - 24
    while (y <= cy + 24) {
        x := MOD_BOX_X - 23
        while (x <= MOD_BOX_X + 23) {
            c := Cap.Pixel(x, y)
            if (((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF) > 200)
                n++
            tot++
            x += 2
        }
        y += 2
    }
    return n / tot >= 0.10
}

; ------------------------- SMART REJOIN: FLOW -------------------------------
; Leaves the game (if in one), gets back into AOTR from whatever screen is showing,
; and walks Slot A > PLAY > LOBBY > PLAY > MISSIONS > OUTSKIRTS > CREATE > MODIFIERS > BACK > START.
; Every click happens only when its screen is actually showing.
; Returns "ok" (START clicked), "fail" or "stop".
SmartRejoin() {
    deadline := A_TickCount + REJOIN_TIMEOUT_MS
    leftAt := 0
    modsDone := ModList().Length = 0
    modsTries := 0
    restarted := false
    homeLaunches := 0
    launchedAt := 0
    lastName := ""
    lastChange := A_TickCount

    ReleaseAll()
    if !RobloxRunning() {
        LaunchGame()
        launchedAt := A_TickCount
    } else {
        ActivateRoblox()
        first := Classify().name
        if (first = "results" || first = "mission" || first = "unknown") {
            RejoinStatus("leaving the game")
            LeaveGame()
            leftAt := A_TickCount
        }
    }

    loop {
        if G.stop
            return "stop"
        if IsHeld() {
            d := PauseHold()
            deadline += d
            lastChange += d
        }
        if (A_TickCount > deadline)
            return "fail"

        if !RobloxRunning() {
            if (!launchedAt || A_TickCount - launchedAt > 45000) {
                RejoinStatus("Roblox is closed - launching AOTR")
                LaunchGame()
                launchedAt := A_TickCount
            }
            Sleep 1000
            continue
        }
        ActivateRoblox()
        EnsureFullscreen()

        name := Classify().name
        if (name != lastName) {
            lastName := name
            lastChange := A_TickCount
        }
        if (A_TickCount - lastChange > STUCK_MS) {
            if restarted
                return "fail"
            RejoinStatus("stuck on '" name "' - restarting Roblox")
            Notify("Smart rejoin was stuck on '" name "' for " STUCK_MS // 1000 "s - restarting Roblox")
            RestartRoblox()
            restarted := true
            launchedAt := A_TickCount
            leftAt := A_TickCount
            lastName := ""
            continue
        }

        switch name {
            case "results", "mission":
                if (!leftAt || A_TickCount - leftAt > 15000) {
                    RejoinStatus("leaving the game")
                    LeaveGame()
                    leftAt := A_TickCount
                }
                Sleep 500

            case "home":
                ; Roblox home page: open AOTR straight away with its game link.
                ; If the link hasn't worked after 2 tries, restart Roblox and launch fresh.
                if (homeLaunches >= 2) {
                    RejoinStatus("game link didn't open - restarting Roblox")
                    RestartRoblox()
                    homeLaunches := 0
                    launchedAt := A_TickCount
                    lastName := ""
                    continue
                }
                RejoinStatus("Roblox home - launching AOTR")
                LaunchGame()
                launchedAt := A_TickCount
                homeLaunches++
                WaitScreenGone("home", 25000)

            case "slot":
                RejoinStatus("selecting Slot A")
                ClickStep("slot", BTN.slotA)
            case "title":
                RejoinStatus("pressing PLAY")
                ClickStep("title", BTN.titlePlay)
            case "lobbytrade":
                RejoinStatus("choosing LOBBY")
                ClickStep("lobbytrade", BTN.lobbyTile)
            case "lobby":
                RejoinStatus("pressing PLAY in the lobby")
                ClickStep("lobby", BTN.lobbyPlay)
            case "mode":
                RejoinStatus("choosing MISSIONS")
                ClickStep("mode", BTN.missions)
            case "map":
                RejoinStatus("choosing OUTSKIRTS > CREATE")
                ClickAt(BTN.outskirts*)
                Sleep 700
                ClickStep("map", BTN.create)
            case "party":
                if !modsDone {
                    RejoinStatus("opening MODIFIERS")
                    ClickStep("party", BTN.modifiers)
                } else {
                    RejoinStatus("pressing START")
                    ClickAt(BTN.start*)
                    if (WaitScreenGone("party", 8000) = "gone")
                        return "ok"
                }
            case "mods":
                RejoinStatus("ticking modifiers")
                modsTries++
                if TickModifiers() {
                    modsDone := true
                } else {
                    SaveSnapshot("modifiers-failed")
                    if (modsTries >= 2) {
                        Notify("Smart rejoin couldn't tick every modifier in: " MOD_TARGETS " - starting anyway (screenshot saved in the debug folder)")
                        modsDone := true
                    } else {
                        RejoinStatus("modifiers not confirmed - reopening the list")
                    }
                }
                ClickStep("mods", BTN.back)

            default:   ; loading or a screen it doesn't know
                Sleep 300
        }
    }
}

RejoinStatus(text) => Status("Rejoin: " text)

RobloxRunning() => WinExist("ahk_exe RobloxPlayerBeta.exe")

ClickAt(x, y) {
    ActivateRoblox()
    MouseMove(x - 8, y, 0)
    Sleep 60
    MouseMove(x, y, 0)
    Sleep 60
    Send("{LButton down}")
    Sleep 70
    Send("{LButton up}")
}

; Click a button, then wait for the screen to change. Returns "gone", "timeout" or "stop".
ClickStep(name, xy, waitMs := 5000) {
    ClickAt(xy*)
    return WaitScreenGone(name, waitMs)
}

WaitScreenGone(name, timeoutMs) {
    deadline := A_TickCount + timeoutMs
    loop {
        Sleep 250
        if G.stop
            return "stop"
        if IsHeld()
            deadline += PauseHold()
        if (Classify().name != name)
            return "gone"
        if (A_TickCount >= deadline)
            return "timeout"
    }
}

; Tick every modifier in MOD_TARGETS that is still empty (never un-ticks anything).
; Pass 1 reads the labels and scrolls until each one is visible. If the labels can't be
; read, pass 2 uses the layout from your recording (top of list, then 3 notches down).
; Returns true when every wanted modifier is confirmed ticked.
TickModifiers() {
    targets := ModList()
    if !targets.Length
        return true
    done := Map()
    misses := 0
    notches := 0
    LogLine("modifiers: want " MOD_TARGETS)
    MouseMove(BTN.modScroll*)          ; hover the list so wheel scrolls reach it
    Sleep 300
    loop 16 {
        if G.stop
            return false
        Sleep 250
        Cap.Grab()
        if (Classify(false).name != "mods") {
            ; one bad read is not enough to give up - the panel may still be fading in
            if (++misses >= 6)
                break
            continue
        }
        misses := 0
        for name in targets {
            if (done.Has(name) || !MOD_LABELS.Has(name))
                continue
            y := FindModLabel(MOD_LABELS[name])
            if (y >= MOD_ROW_MIN && y <= MOD_ROW_MAX && TickAt(y, name))
                done[name] := true
        }
        if (done.Count = targets.Length)
            return true
        if (notches >= 8)
            break
        ScrollMods(1)
        notches++
    }
    LogLine("modifiers: labels gave " done.Count "/" targets.Length " - trying the recorded layout")
    return TickByRecordedLayout(targets, done)
}

; Fallback rows from your recording: NIGHTMARE with the list at the top,
; the rest after scrolling 3 notches down.
TickByRecordedLayout(targets, done) {
    static TOP := Map("NIGHTMARE", 744)
    static DOWN3 := Map("ODDBALL", 521, "INJURY PRONE", 600, "CHRONIC INJURIES", 679, "FOG", 757)
    ScrollMods(-12)                      ; back to the top of the list
    Sleep 500
    for name, y in TOP
        if (HasVal(targets, name) && !done.Has(name) && TickAt(y, name))
            done[name] := true
    ScrollMods(3)
    Sleep 600
    for name, y in DOWN3
        if (HasVal(targets, name) && !done.Has(name) && TickAt(y, name))
            done[name] := true
    ok := done.Count = targets.Length
    if !ok {
        missing := ""
        for name in targets
            if !done.Has(name)
                missing .= (missing = "" ? "" : ", ") name
        LogLine("modifiers: still not ticked: " missing)
    }
    return ok
}

; Click a tick box until it reads as ticked (max 3 clicks). Returns true if ticked.
TickAt(y, name := "") {
    loop 3 {
        Cap.Grab()
        if IsTicked(y) {
            LogLine("modifiers: " name " ticked (row y=" y ")")
            return true
        }
        ClickAt(MOD_BOX_X, y)
        MouseMove(BTN.modScroll*)       ; move off the box so hover glow doesn't fool the check
        Sleep 450
    }
    Cap.Grab()
    return IsTicked(y)
}

; Scroll the modifier list: positive = down, negative = up.
ScrollMods(notches) {
    ActivateRoblox()
    MouseMove(BTN.modScroll[1] + 4, BTN.modScroll[2], 0)
    Sleep 60
    MouseMove(BTN.modScroll*)
    Sleep 120
    loop Abs(notches) {
        Send(notches > 0 ? "{WheelDown}" : "{WheelUp}")
        Sleep 320
    }
}

HasVal(arr, v) {
    for x in arr
        if (x = v)
            return true
    return false
}

; ---------------------------- DEBUG LOG -------------------------------------
; debug\log.txt gets every status change; debug\*.png are screenshots taken when a step fails.
LogLine(text) {
    static dir := A_ScriptDir "\debug"
    try {
        DirCreate(dir)
        f := dir "\log.txt"
        if (FileExist(f) && FileGetSize(f) > 2000000)
            FileMove(f, dir "\log-old.txt", true)
        FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "  " text "`n", f, "UTF-8")
    }
}

SaveSnapshot(tag) {
    dir := A_ScriptDir "\debug"
    try {
        DirCreate(dir)
        Cap.Grab()
        path := dir "\" FormatTime(, "yyyyMMdd-HHmmss") "-" tag ".png"
        Cap.SavePng(path)
        LogLine("screenshot saved: " path)
        ; keep only the newest 30 screenshots
        files := []
        Loop Files dir "\*.png"
            files.Push(A_LoopFileFullPath)
        while (files.Length > 30)
            FileDelete(files.RemoveAt(1))
    }
}

LeaveGame() {
    ActivateRoblox()
    for k in ["Escape", "l", "Enter"] {
        Send("{" k " down}")
        Sleep 80
        Send("{" k " up}")
        Sleep k = "Escape" ? 1000 : 400
    }
}

LaunchGame() {
    try Run("roblox://experiences/start?placeId=" PLACE_ID)
}

RestartRoblox() {
    loop 5 {
        if !ProcessExist("RobloxPlayerBeta.exe")
            break
        ProcessClose("RobloxPlayerBeta.exe")
        Sleep 800
    }
    Sleep 3000
    LaunchGame()
}

; Roblox sometimes comes back windowed after a relaunch - F11 makes it fullscreen again.
EnsureFullscreen() {
    static lastTry := 0
    if (A_TickCount - lastTry < 20000)
        return
    try {
        WinGetPos(&x, &y, &w, &h, "ahk_exe RobloxPlayerBeta.exe")
        if (x <= 0 && y <= 0 && w >= A_ScreenWidth && h >= A_ScreenHeight)
            return
        lastTry := A_TickCount
        if (WinGetMinMax("ahk_exe RobloxPlayerBeta.exe") = -1)
            WinRestore("ahk_exe RobloxPlayerBeta.exe")
        ActivateRoblox()
        Sleep 200
        Send("{F11}")
        Sleep 1500
    }
}

MOD_KNOWN() {
    out := ""
    for name in MOD_LABELS
        out .= (out = "" ? "" : ", ") name
    return out
}

ModList() {
    out := []
    for name in StrSplit(MOD_TARGETS, ",", " `t")
        if name != ""
            out.Push(StrUpper(name))
    return out
}

; ---------------------------- TEST MODE -------------------------------------
; AutoHotkey64.exe AOTR-Farm.ahk --test frame1.png frame2.png ...
if (A_Args.Length >= 2 && A_Args[1] = "--test") {
    for i, f in A_Args {
        if i = 1
            continue
        Cap.LoadFile(f)
        s := Detect(false)
        sc := Classify(false)
        line := ""
        for name, v in sc.scores
            line .= Format(" {}={:.2f}", name, v)
        extra := ""
        if (sc.name = "mods") {
            for name in MOD_LABELS {
                y := FindModLabel(MOD_LABELS[name])
                extra .= "  " name "=" (y ? y (IsTicked(y) ? "[x]" : "[ ]") : "-")
            }
        }
        FileAppend(Format("{}`tscreen={}`tresults={} hud={:.2f}`t{}{}`n", f, sc.name, s.results, s.hud, line, extra), "*")
    }
    ExitApp
}

; ---------------------------- STATE -----------------------------------------
G := {}
G.running := false
G.stop := false
G.paused := false
G.pauseShift := 0
G.state := "Idle - press F8 on a results screen"
G.missions := 0
G.wins := 0
G.fails := 0
G.rejoins := 0
G.sinceRejoin := 0
G.startTick := 0
G.hudAt := 0
G.lastMission := "--:--"
G.forceRejoin := false
Held := Map()
OV := ""
OV_STATE := ""
OV_STATS := ""
SG := ""
SGC := Map()

; control panel look
APP_NAME := "AOTR Farm V2 (Fros)"
UI_W := 720, UI_H := 600
C_BG := "12141A", C_SIDE := "0C0E12", C_CARD := "1A1E26", C_LINE := "262B35"
C_GOLD := "F2C14E", C_GOLDH := "FFD46E", C_TEXT := "E8EAED", C_MUTED := "8B93A1", C_DIM := "5C6370"
C_GOOD := "6FD08C", C_BAD := "FF6B6B", C_BTN := "262B36", C_BTNH := "343A47", C_EDIT := "1E232B"
UI := {page: "", pages: Map(), nav: Map(), btn: Map(), chips: [], mods: Map(), colors: Map()
     , hover: 0, mode: 1, hookShown: false, filling: false, pic: true, tiles: Map(), pill: "", stateTxt: "", hookBtn: ""}

DllCall("winmm\timeBeginPeriod", "UInt", 1)
OnExit(Cleanup)

; Test helper: AutoHotkey64.exe AOTR-Farm-V2-Fros.ahk --shot <folder>
; renders every control panel page off-screen to PNGs, then exits.
if (A_Args.Length >= 2 && A_Args[1] = "--shot") {
    G.missions := 12, G.wins := 11, G.fails := 1, G.rejoins := 1, G.lastMission := "01:08"
    G.state := "Fighting"
    BuildPanel()
    FillSettings()
    SG.Show("x-4000 y100 w" UI_W " h" UI_H " NoActivate")
    for pg in ["home", "rejoin", "discord", "fight", "timeouts"] {
        UIShowPage(pg)
        Sleep 250
        PanelShot(A_Args[2] "\panel-" pg ".png")
    }
    ExitApp
}

if (A_ScreenWidth != 1920 || A_ScreenHeight != 1080)
    MsgBox("Your screen is " A_ScreenWidth "x" A_ScreenHeight ".`nThis macro was tuned for 1920x1080 fullscreen, so detection may not work.", "AOTR Farm", "Icon!")

BuildOverlay()
SetTimer(UpdateOverlay, 1000)
A_TrayMenu.Insert("1&", "Settings (F10)", ShowSettings)
A_TrayMenu.Insert("2&")

; ---------------------------- HOTKEYS ---------------------------------------
F8::StartMacro()
F6::TogglePause()
F7::StopMacro()
F9::ShowDetection()
F10::ShowSettings()

; ---------------------------- MAIN LOOP -------------------------------------
StartMacro(*) {
    if G.running
        return
    G.stop := false
    G.paused := false
    SetTimer(MainLoop, -1)
}

TogglePause(*) {
    if !G.running
        return
    G.paused := !G.paused
}

StopMacro(*) {
    if !G.running
        return
    G.stop := true
    G.paused := false
    Status("Stopping...")
}

MainLoop() {
    G.running := true
    G.startTick := A_TickCount
    try {
        combat := LoadRecording(COMBAT_FILE)
        rejoin := REJOIN_MODE = "recording" ? LoadRecording(REJOIN_FILE) : ""
    } catch as err {
        MsgBox(err.Message, "AOTR Farm", "Iconx")
        G.running := false
        Status("Idle - fix the error and press F8")
        return
    }
    rejoinEnd := rejoin ? LastClickTime(rejoin) + 500 : 0
    rejoinFails := 0
    retryFails := 0
    loadTimeout := LOAD_TIMEOUT_MS
    hudQpc := 0

    pendingPing := ""

    ActivateRoblox()
    if G.forceRejoin {
        G.forceRejoin := false
        next := "rejoin"
    } else {
        Status("Looking at the screen...")
        st := WaitForState(["results", "mission"], 15000)
        next := st = "results" ? "results" : st = "mission" ? "midmission" : st = "stop" ? "stop" : "rejoin"
    }
    Notify("**AOTR Farm started**")

    while !G.stop && next != "stop" {
        switch next {
            case "results":
                if G.hudAt {
                    ; a mission we were tracking just ended: count it
                    Sleep 700
                    s := Detect()
                    if (WEBHOOK != "" && WEBHOOK_PICTURE)
                        SaveShot("last-results", false)   ; the screen Detect() just looked at
                    G.missions++
                    G.sinceRejoin++
                    if s.win
                        G.wins++
                    else
                        G.fails++
                    G.lastMission := FmtTime(A_TickCount - G.hudAt)
                    G.hudAt := 0
                    if (WEBHOOK_EVERY > 0 && Mod(G.missions, WEBHOOK_EVERY) = 0)
                        pendingPing := Summary()   ; sent once the next mission is loading
                }
                if (G.forceRejoin || (REJOIN_EVERY > 0 && G.sinceRejoin >= REJOIN_EVERY)) {
                    G.forceRejoin := false
                    if pendingPing != "" {
                        Notify(pendingPing, ShotPath("last-results"))
                        pendingPing := ""
                    }
                    next := "rejoin"
                    rejoinFails := 0
                    continue
                }
                Status("Clicking Retry")
                if !ClickRetry() {
                    next := G.stop ? "stop" : "rejoin"
                    continue
                }
                ; the panel stays up during the "STARTING (2s)" countdown - wait for it to close
                Status("Starting...")
                r := WaitForState(["mission", "other"], 20000)
                if (r = "stop") {
                    next := "stop"
                    continue
                }
                if (r = "timeout") {
                    retryFails++
                    next := retryFails >= 3 ? "rejoin" : "results"
                    continue
                }
                if pendingPing != "" {
                    Notify(pendingPing, ShotPath("last-results"))
                    pendingPing := ""
                }
                loadTimeout := LOAD_TIMEOUT_MS
                next := "loading"

            case "loading":
                Status("Loading mission...")
                r := WaitForState(["mission", "results"], loadTimeout)
                if (r = "mission") {
                    hudQpc := NowMs()
                    G.hudAt := A_TickCount
                    rejoinFails := 0
                    retryFails := 0
                    next := "combat"
                } else if (r = "results") {
                    retryFails++
                    next := retryFails >= 3 ? "rejoin" : "results"
                } else if (r = "stop") {
                    next := "stop"
                } else {
                    next := "rejoin"
                }

            case "combat":
                Status("Fighting")
                r := PlayTimeline(combat, COMBAT_ANCHOR_MS, 1e12, COMBAT_ANCHOR_MS, hudQpc, true)
                if (r = "timeout")
                    GameTooLong()
                next := r = "results" ? "results" : r = "stop" ? "stop" : (r = "crash" || r = "timeout") ? "rejoin" : "overtime"

            case "overtime":
                Status("Waiting for the mission to end")
                r := WaitForResultsOvertime(G.hudAt + MISSION_TIMEOUT_MS)
                if (r = "timeout")
                    GameTooLong()
                next := r = "results" ? "results" : r = "stop" ? "stop" : "rejoin"

            case "midmission":
                Status("Already in a mission - waiting for it to end")
                G.hudAt := A_TickCount
                r := WaitForState(["results"], MISSION_TIMEOUT_MS)
                if (r = "timeout")
                    GameTooLong()
                next := r = "results" ? "results" : r = "stop" ? "stop" : "rejoin"

            case "rejoin":
                rejoinFails++
                if (rejoinFails > MAX_REJOIN_TRIES) {
                    Status("Stuck - stopped after " MAX_REJOIN_TRIES " rejoin attempts")
                    Notify("**AOTR Farm is STUCK and has stopped** - " MAX_REJOIN_TRIES " rejoins in a row didn't reach a mission.`n" Summary(), SaveShot("stuck"))
                    next := "stop"
                    continue
                }
                G.rejoins++
                G.sinceRejoin := 0
                G.hudAt := 0
                Status("Rejoining (attempt " rejoinFails ")")
                if rejoinFails > 1
                    Notify("Something went wrong - rejoin attempt " rejoinFails " of " MAX_REJOIN_TRIES)
                ReleaseAll()
                if (REJOIN_MODE = "recording") {
                    r := PlayTimeline(rejoin, 0, rejoinEnd, 0, NowMs(), false)
                    loadTimeout := REJOIN_TIMEOUT_MS
                } else {
                    r := SmartRejoin()
                    if (r = "fail")
                        continue        ; try again (counts as a failed rejoin)
                    Status("Rejoin done - waiting for the mission")
                    loadTimeout := LOAD_TIMEOUT_MS + 30000
                }
                if (r = "stop") {
                    next := "stop"
                    continue
                }
                next := "loading"
        }
    }

    ReleaseAll()
    G.running := false
    G.paused := false
    G.hudAt := 0
    if InStr(G.state, "Stuck") != 1
        Status("Stopped - press F8 to start")
    Notify("AOTR Farm stopped. " Summary())
}

; Play recorded events. Event time `anchorMs` happens at `startQpc`.
; Returns "done", "results" (results screen showed up) or "stop".
PlayTimeline(ev, fromMs, toMs, anchorMs, startQpc, watchResults) {
    shift0 := G.pauseShift
    lastCheck := 0
    for e in ev {
        if e.t < fromMs
            continue
        if e.t > toMs
            break
        loop {
            if G.stop {
                ReleaseAll()
                return "stop"
            }
            if IsHeld()
                PauseHold()
            now := NowMs()
            if (watchResults && now - lastCheck >= CHECK_EVERY_MS) {
                lastCheck := now
                if (Detect().state = "results") {
                    ReleaseAll()
                    return "results"
                }
                if (G.hudAt && A_TickCount - G.hudAt > MISSION_TIMEOUT_MS) {
                    ReleaseAll()
                    return "timeout"        ; game is taking too long - treat as stuck
                }
                if Crashed() {
                    ReleaseAll()
                    return "crash"
                }
                now := NowMs()
            }
            rem := startQpc + (e.t - anchorMs) + (G.pauseShift - shift0) - now
            if rem <= 0
                break
            Sleep(rem > 25 ? Min(rem - 8, 40) : 1)
        }
        DoEvent(e)
    }
    ReleaseAll()
    return "done"
}

; Poll the screen until one of `wanted` states shows. Returns that state, "timeout" or "stop".
WaitForState(wanted, timeoutMs) {
    deadline := A_TickCount + timeoutMs
    loop {
        if G.stop
            return "stop"
        if IsHeld()
            deadline += PauseHold()
        st := Detect().state
        for w in wanted
            if st = w
                return w
        if (A_TickCount >= deadline || Crashed())
            return "timeout"
        Sleep 100
    }
}

; Roblox closed or crashed (only acted on with the smart rejoin, which can relaunch it).
Crashed() => REJOIN_MODE = "smart" && !RobloxRunning()

WaitForResultsOvertime(deadline) {
    keys := OVERTIME_KEYS = "" ? [] : StrSplit(OVERTIME_KEYS, ",", " ")
    i := 0
    lastKey := 0
    loop {
        if G.stop
            return "stop"
        if IsHeld()
            deadline += PauseHold()
        if (Detect().state = "results")
            return "results"
        if (A_TickCount >= deadline || Crashed())
            return "timeout"
        if (keys.Length && A_TickCount - lastKey >= OVERTIME_EVERY_MS) {
            k := keys[Mod(i, keys.Length) + 1]
            i++
            Send("{" k " down}")
            Sleep 60
            Send("{" k " up}")
            lastKey := A_TickCount
        }
        Sleep 150
    }
}

ClickRetry() {
    loop 12 {
        if G.stop
            return false
        ActivateRoblox()
        MouseMove(RETRY_X - 8, RETRY_Y, 0)
        Sleep 50
        MouseMove(RETRY_X, RETRY_Y, 0)
        Sleep 50
        Send("{LButton down}")
        Sleep 60
        Send("{LButton up}")
        Sleep 400
        s := Detect()
        if (!s.results || s.retry < 0.3)   ; panel gone, or Retry turned into green "STARTING"
            return true
    }
    return false
}

; Paused with F6, or the settings window has focus (so keys never go into it).
IsHeld() => G.paused || SettingsActive()
SettingsActive() => SG && WinActive("ahk_id " SG.Hwnd)

PauseHold() {
    ReleaseAll()
    prev := G.state
    t0 := A_TickCount
    while (IsHeld() && !G.stop) {
        Status(G.paused ? "Paused - F6 to resume" : "Paused while settings are open")
        Sleep 100
    }
    d := A_TickCount - t0
    G.pauseShift += d
    if G.hudAt
        G.hudAt += d            ; paused time doesn't count toward the game time limit
    if !G.stop {
        Status(prev)
        ActivateRoblox()
    }
    return d
}

; ---------------------------- RECORDINGS ------------------------------------
LoadRecording(file) {
    path := A_ScriptDir "\" file
    if !FileExist(path)
        throw Error("Can't find " file " next to this script.")
    ev := []
    t := 0
    Loop Read path {
        parts := StrSplit(Trim(A_LoopReadLine, " `t`r"), "|")
        if (parts.Length < 3 || !RegExMatch(parts[1], "^(MOVE|MOUSE_DOWN|MOUSE_UP|MOUSE_WHEEL|KEY_DOWN|KEY_UP)$"))
            continue
        t += Number(parts[2])
        ev.Push({t: t, type: parts[1], data: parts[3]})
    }
    if !ev.Length
        throw Error(file " has no events.")
    return ev
}

LastClickTime(ev) {
    i := ev.Length
    while i >= 1 {
        if (ev[i].type = "MOUSE_UP" || ev[i].type = "MOUSE_DOWN")
            return ev[i].t
        i--
    }
    return ev[ev.Length].t
}

DoEvent(e) {
    switch e.type {
        case "MOVE":
            xy := StrSplit(e.data, ",")
            MouseMove(Integer(xy[1]), Integer(xy[2]), 0)
        case "KEY_DOWN", "MOUSE_DOWN":
            Send("{" e.data " down}")
            Held[e.data] := true
        case "KEY_UP", "MOUSE_UP":
            Send("{" e.data " up}")
            if Held.Has(e.data)
                Held.Delete(e.data)
        case "MOUSE_WHEEL":
            Send(e.data = "Up" ? "{WheelUp}" : "{WheelDown}")
    }
}

ReleaseAll() {
    for k in Held
        Send("{" k " up}")
    Held.Clear()
}

; ---------------------------- HELPERS ---------------------------------------
NowMs() {
    static freq := 0
    if !freq
        DllCall("QueryPerformanceFrequency", "Int64*", &freq)
    c := 0
    DllCall("QueryPerformanceCounter", "Int64*", &c)
    return c * 1000 / freq
}

ActivateRoblox() {
    if (WinExist("ahk_exe RobloxPlayerBeta.exe") && !WinActive("ahk_exe RobloxPlayerBeta.exe"))
        WinActivate("ahk_exe RobloxPlayerBeta.exe")
}

FmtTime(ms) {
    s := ms // 1000
    if s >= 3600
        return Format("{}:{:02}:{:02}", s // 3600, Mod(s // 60, 60), Mod(s, 60))
    return Format("{:02}:{:02}", s // 60, Mod(s, 60))
}

Summary() => Format("Missions **{}** (wins {}, fails {}) | last mission {} | rejoins {} | run time {}"
    , G.missions, G.wins, G.fails, G.lastMission, G.rejoins, G.startTick ? FmtTime(A_TickCount - G.startTick) : "--:--")

; Send a Discord message. img = a picture file to attach (only used when pictures are on).
Notify(msg, img := "") {
    if WEBHOOK != ""
        SendWebhook(WEBHOOK, msg, WEBHOOK_PICTURE ? img : "")
}

; A game ran past the time limit: tell Discord (with a picture) before rejoining.
GameTooLong() {
    lim := FmtMS(MISSION_TIMEOUT_MS // 1000)
    Status("Game went past " lim " - rejoining")
    Notify("Game went past **" lim "** - looks stuck, rejoining.", SaveShot("too-long"))
}

ShotPath(name) => A_ScriptDir "\debug\" name ".jpg"

; Save what's on screen now (grab := false reuses the last screen check) as debug\<name>.jpg.
; Returns the file path, or "" if pictures are off / it failed.
SaveShot(name, grab := true) {
    if !WEBHOOK_PICTURE
        return ""
    try {
        DirCreate(A_ScriptDir "\debug")
        if grab
            Cap.Grab()
        path := ShotPath(name)
        return Cap.SavePng(path) ? path : ""
    }
    return ""
}

JsonEsc(s) => StrReplace(StrReplace(StrReplace(StrReplace(s, "\", "\\"), '"', '\"'), "`n", "\n"), "`r", "")

; Returns the HTTP status (200/204 = delivered) or 0 on a network error.
; With img, the picture is uploaded as an attachment (multipart form, the way Discord expects it).
SendWebhook(url, msg, img := "") {
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(5000, 5000, 10000, 20000)
        req.Open("POST", url, false)
        json := '{"username":"AOTR Farm V2","content":"' JsonEsc(msg) '"}'
        if (img != "" && FileExist(img)) {
            b := "----AOTRFarm" A_TickCount
            head := "--" b "`r`nContent-Disposition: form-data; name=`"payload_json`"`r`nContent-Type: application/json`r`n`r`n" json
                  . "`r`n--" b "`r`nContent-Disposition: form-data; name=`"files[0]`"; filename=`"screen.jpg`"`r`nContent-Type: image/jpeg`r`n`r`n"
            tail := "`r`n--" b "--`r`n"
            hb := Buffer(StrPut(head, "UTF-8")), hLen := StrPut(head, hb, "UTF-8") - 1
            tb := Buffer(StrPut(tail, "UTF-8")), tLen := StrPut(tail, tb, "UTF-8") - 1
            file := FileRead(img, "RAW")
            total := hLen + file.Size + tLen
            arr := ComObjArray(0x11, total)            ; byte array for WinHttp
            pData := 0
            DllCall("oleaut32\SafeArrayAccessData", "Ptr", ComObjValue(arr), "Ptr*", &pData)
            DllCall("RtlMoveMemory", "Ptr", pData, "Ptr", hb, "UPtr", hLen)
            DllCall("RtlMoveMemory", "Ptr", pData + hLen, "Ptr", file, "UPtr", file.Size)
            DllCall("RtlMoveMemory", "Ptr", pData + hLen + file.Size, "Ptr", tb, "UPtr", tLen)
            DllCall("oleaut32\SafeArrayUnaccessData", "Ptr", ComObjValue(arr))
            req.SetRequestHeader("Content-Type", "multipart/form-data; boundary=" b)
            req.Send(arr)
        } else {
            req.SetRequestHeader("Content-Type", "application/json; charset=utf-8")
            req.Send(json)
        }
        return req.Status
    }
    return 0
}

FmtMS(sec) => Format("{}:{:02}", sec // 60, Mod(sec, 60))

; "1:30" -> 90, "90" -> 90
ParseMS(v, def) {
    v := Trim(v)
    if RegExMatch(v, "^(\d+):(\d{1,2})$", &m)
        return m[1] * 60 + m[2]
    return IsNumber(v) ? Round(v + 0) : def
}

ShowDetection(*) {
    Cap.Grab()
    s := Detect(false)
    sc := Classify(false)
    res := s.results ? (s.win ? "  (WIN)" : "  (FAIL)") : ""
    menus := ""
    for name, v in sc.scores
        menus .= Format("{} {:.2f}  ", name, v)
    extra := ""
    if (sc.name = "home") {
        extra := "`nRoblox home page - the macro opens AOTR with its game link from here."
    } else if (sc.name = "mods") {
        extra := "`nModifiers:"
        for name in ModList() {
            y := MOD_LABELS.Has(name) ? FindModLabel(MOD_LABELS[name]) : 0
            extra .= "  " name (y ? (IsTicked(y) ? " [x]" : " [ ]") : " (not visible)")
        }
    }
    ToolTip(Format("AOTR Farm sees: {}{}`nHUD {:.2f} | Leave {:.2f} | Modifiers {:.2f} | Retry {:.2f} | Border {:.2f} | Title {:.2f}`nMenus: {}{}"
        , StrUpper(sc.name), res, s.hud, s.leave, s.mod, s.retry, s.border, s.title, menus, extra), 10, 200)
    SetTimer(() => ToolTip(), -8000)
}

; ---------------------------- OVERLAY ---------------------------------------
BuildOverlay() {
    global OV, OV_STATE, OV_STATS
    OV := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20", APP_NAME " overlay")
    OV.BackColor := C_SIDE
    OV.MarginX := 0
    OV.Add("Text", "x0 y0 w3 h128 Background" C_GOLD)        ; gold accent bar
    OV.SetFont("s10 bold c" C_GOLD, "Segoe UI")
    OV.Add("Text", "x14 y8 w256", APP_NAME)
    OV.SetFont("s9 norm c" C_TEXT, "Segoe UI")
    OV_STATE := OV.Add("Text", "x14 y30 w256 h18", "")
    OV.SetFont("s9 norm c" C_MUTED, "Segoe UI")
    OV_STATS := OV.Add("Text", "x14 y50 w256 h54", "")
    OV.SetFont("s8 norm c" C_DIM, "Segoe UI")
    OV.Add("Text", "x14 y106 w256", "F8 start · F6 pause · F7 stop · F10 panel")
    OV.Show("x10 y70 w276 h128 NoActivate")
    WinSetTransparent(235, OV)
    ; keep the overlay out of screen captures so it never hides what the macro is looking at
    DllCall("SetWindowDisplayAffinity", "Ptr", OV.Hwnd, "UInt", 0x11)
    UpdateOverlay()
}

Status(text) {
    if (text != G.state)
        LogLine(text)
    G.state := text
    UpdateOverlay()
}

UpdateOverlay(*) {
    if !OV
        return
    runT := G.startTick ? FmtTime(A_TickCount - G.startTick) : "--:--"
    misT := G.hudAt ? FmtTime(A_TickCount - G.hudAt) : "--:--"
    nextRj := REJOIN_EVERY > 0 ? Max(REJOIN_EVERY - G.sinceRejoin, 0) : "-"
    OV_STATE.Value := (G.paused ? "PAUSED - " : "") G.state (G.forceRejoin && G.running ? "  [rejoin queued]" : "")
    OV_STATS.Value := Format("Missions {}   Wins {}   Fails {}`nMission {}   Last {}   Run {}`nRejoins {}   Safety rejoin in {}"
        , G.missions, G.wins, G.fails, misT, G.lastMission, runT, G.rejoins, nextRj)
    UpdatePanel()
}

Cleanup(*) {
    ReleaseAll()
    DllCall("winmm\timeEndPeriod", "UInt", 1)
    return 0
}

; ---------------------------- SETTINGS --------------------------------------
Num(v, def) {
    v := Trim(v)
    return IsNumber(v) ? Integer(v) : def
}

LoadSettings() {
    global
    if !FileExist(INI_FILE)
        return
    REJOIN_EVERY       := Num(IniRead(INI_FILE, "Settings", "RejoinEvery", REJOIN_EVERY), REJOIN_EVERY)
    MAX_REJOIN_TRIES   := Num(IniRead(INI_FILE, "Settings", "MaxRejoinTries", MAX_REJOIN_TRIES), MAX_REJOIN_TRIES)
    WEBHOOK            := Trim(IniRead(INI_FILE, "Settings", "Webhook", WEBHOOK))
    WEBHOOK_EVERY      := Num(IniRead(INI_FILE, "Settings", "WebhookEvery", WEBHOOK_EVERY), WEBHOOK_EVERY)
    COMBAT_ANCHOR_MS   := Num(IniRead(INI_FILE, "Settings", "FightStartOffsetMs", COMBAT_ANCHOR_MS), COMBAT_ANCHOR_MS)
    OVERTIME_KEYS      := Trim(IniRead(INI_FILE, "Settings", "OvertimeKeys", OVERTIME_KEYS))
    LOAD_TIMEOUT_MS    := Num(IniRead(INI_FILE, "Settings", "LoadTimeoutSec", LOAD_TIMEOUT_MS // 1000), LOAD_TIMEOUT_MS // 1000) * 1000
    MISSION_TIMEOUT_MS := Num(IniRead(INI_FILE, "Settings", "MissionTimeoutSec", MISSION_TIMEOUT_MS // 1000), MISSION_TIMEOUT_MS // 1000) * 1000
    REJOIN_TIMEOUT_MS  := Num(IniRead(INI_FILE, "Settings", "RejoinTimeoutSec", REJOIN_TIMEOUT_MS // 1000), REJOIN_TIMEOUT_MS // 1000) * 1000
    REJOIN_MODE        := IniRead(INI_FILE, "Settings", "RejoinMode", REJOIN_MODE) = "recording" ? "recording" : "smart"
    MOD_TARGETS        := Trim(IniRead(INI_FILE, "Settings", "Modifiers", MOD_TARGETS))
    STUCK_MS           := Num(IniRead(INI_FILE, "Settings", "StuckSec", STUCK_MS // 1000), STUCK_MS // 1000) * 1000
    WEBHOOK_PICTURE    := Num(IniRead(INI_FILE, "Settings", "WebhookPicture", WEBHOOK_PICTURE), 1) != 0
}

SaveSettings() {
    IniWrite(REJOIN_EVERY, INI_FILE, "Settings", "RejoinEvery")
    IniWrite(MAX_REJOIN_TRIES, INI_FILE, "Settings", "MaxRejoinTries")
    IniWrite(WEBHOOK, INI_FILE, "Settings", "Webhook")
    IniWrite(WEBHOOK_EVERY, INI_FILE, "Settings", "WebhookEvery")
    IniWrite(COMBAT_ANCHOR_MS, INI_FILE, "Settings", "FightStartOffsetMs")
    IniWrite(OVERTIME_KEYS, INI_FILE, "Settings", "OvertimeKeys")
    IniWrite(LOAD_TIMEOUT_MS // 1000, INI_FILE, "Settings", "LoadTimeoutSec")
    IniWrite(MISSION_TIMEOUT_MS // 1000, INI_FILE, "Settings", "MissionTimeoutSec")
    IniWrite(REJOIN_TIMEOUT_MS // 1000, INI_FILE, "Settings", "RejoinTimeoutSec")
    IniWrite(REJOIN_MODE, INI_FILE, "Settings", "RejoinMode")
    IniWrite(MOD_TARGETS, INI_FILE, "Settings", "Modifiers")
    IniWrite(STUCK_MS // 1000, INI_FILE, "Settings", "StuckSec")
    IniWrite(WEBHOOK_PICTURE ? 1 : 0, INI_FILE, "Settings", "WebhookPicture")
}

; ---------------------------- CONTROL PANEL (F10) ---------------------------
; Simple dark panel: Home / Rejoin / Discord / Fight / Timers.
; Every setting is its own row: a big name, one plain sentence, and its control.
; Changes save by themselves. Blocks sit side by side (nothing overlaps).

ShowSettings(*) {
    global SG
    if !SG
        BuildPanel()
    FillSettings()
    UIShowPage(UI.page = "" ? "home" : UI.page)
    SG.Show("w" UI_W " h" UI_H)
    SetTimer(UIHoverTick, 120)
}

BuildPanel() {
    global SG
    SG := Gui("+AlwaysOnTop -MaximizeBox", APP_NAME)
    SG.BackColor := C_BG
    SG.MarginX := 0
    SG.MarginY := 0
    SG.OnEvent("Close", (*) => SG.Hide())
    ; dark title bar (Windows 10 2004+) and a matching caption colour (Windows 11)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SG.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SG.Hwnd, "Int", 35, "Int*", 0x120E0C, "Int", 4)

    ; ---- sidebar
    SG.SetFont("s15 bold c" C_GOLD, "Segoe UI")
    SG.Add("Text", "x0 y0 w180 h60 +0x200 Background" C_SIDE, "   AOTR FARM")
    SG.SetFont("s9 norm c" C_MUTED, "Segoe UI")
    SG.Add("Text", "x0 y60 w180 h36 Background" C_SIDE, "     " SubStr(APP_NAME, 11))
    y := 96
    for item in [["home", "Home"], ["rejoin", "Rejoin"], ["discord", "Discord"], ["fight", "Fight"], ["timeouts", "Timers"]] {
        bar := SG.Add("Text", Format("x0 y{} w4 h48 Background{}", y, C_SIDE))
        SG.SetFont("s11 norm c" C_MUTED, "Segoe UI")
        t := SG.Add("Text", Format("x4 y{} w176 h48 +0x200 Background{}", y, C_SIDE), "    " item[2])
        t.OnEvent("Click", UIShowPage.Bind(item[1]))
        UI.nav[item[1]] := {bar: bar, text: t}
        y += 48
    }
    SG.Add("Text", Format("x0 y{} w180 h{} Background{}", y, UI_H - y - 78, C_SIDE))
    SG.SetFont("s8 norm c" C_DIM, "Segoe UI")
    SG.Add("Text", Format("x0 y{} w20 h78 Background{}", UI_H - 78, C_SIDE))
    SG.Add("Text", Format("x20 y{} w160 h78 Background{}", UI_H - 78, C_SIDE)
        , "KEYBOARD`nF8  start      F6  pause`nF7  stop       F9  check`nF10  this window")

    BuildHome()
    BuildRejoinPage()
    BuildDiscordPage()
    BuildFightPage()
    BuildTimersPage()

    ; ---- footer (all pages)
    fy := UI_H - 62
    SG.Add("Text", Format("x204 y{} w492 h1 Background{}", fy, C_LINE))
    SG.SetFont("s9 norm c" C_GOOD, "Segoe UI")
    SGC["Msg"] := SG.Add("Text", Format("x204 y{} w370 h40 +0x200", fy + 12), "")
    UIButton("", 596, fy + 14, 100, 34, "Done", "primary", (*) => SG.Hide())
}

; ---- pages ---------------------------------------------------------------
BuildHome() {
    pg := "home"
    UITitle(pg, "Home", "Press Start and let it farm. The little box in your game shows what it's doing.")
    SG.SetFont("s10 bold c" C_MUTED, "Segoe UI")
    UI.pill := P(pg, SG.Add("Text", "x204 y106 w130 h32 Center +0x200 Background" C_CARD, "●  READY"))
    SG.SetFont("s10 norm c" C_TEXT, "Segoe UI")
    UI.stateTxt := P(pg, SG.Add("Text", "x344 y106 w352 h32 +0x200", ""))
    UI.tiles := Map()
    xs := [204, 330, 456, 582]
    for i, lbl in ["Games", "Wins", "Losses", "Rejoins"]
        UI.tiles[lbl] := UITile(pg, xs[i], 152, lbl, "s20", lbl = "Wins" ? C_GOOD : lbl = "Losses" ? C_BAD : C_TEXT)
    for i, lbl in ["Running for", "This game", "Last game", "Next rejoin"]
        UI.tiles[lbl] := UITile(pg, xs[i], 248, lbl, "s13", C_TEXT)
    UIButton(pg, 204, 346, 114, 40, "▶  Start", "primary", PanelStart)
    UIButton(pg, 330, 346, 114, 40, "❚❚  Pause", "secondary", (*) => TogglePause())
    UIButton(pg, 456, 346, 114, 40, "■  Stop", "secondary", (*) => StopMacro())
    UIButton(pg, 582, 346, 114, 40, "Check screen", "secondary", PanelTest)
    SG.SetFont("s10 bold c" C_TEXT, "Segoe UI")
    P(pg, SG.Add("Text", "x204 y404 w492 h24", "How to start"))
    SG.SetFont("s9 norm c" C_MUTED, "Segoe UI")
    P(pg, SG.Add("Text", "x204 y430 w492 h96"
        , "1.  Open Roblox in fullscreen.`n2.  Go into Attack on Titan Revolution (an end-of-game screen is perfect).`n3.  Press Start here, or F8 on your keyboard.`n4.  Press F7 any time to stop."))
}

BuildRejoinPage() {
    pg := "rejoin"
    UITitle(pg, "Rejoin", "Sometimes the macro leaves and joins again, so it never gets stuck.")
    UIRow(pg, 100, "Rejoin every", "After this many games it leaves and joins again.`n0 = only when it gets stuck.")
    UIStepper(pg, 568, 112, "RejoinEvery", 1, 0, 999)
    UIRow(pg, 176, "Tries before stopping", "If joining back fails this many times in a row, it stops and tells you.")
    UIStepper(pg, 568, 188, "MaxRejoin", 1, 1, 20)
    UIRow(pg, 252, "How to rejoin", "Smart looks at the screen (best).`nOld way replays your recorded clicks.")
    UIChip(pg, 476, 264, 108, "Smart", () => UI.mode = 1, (*) => UISetMode(1))
    UIChip(pg, 588, 264, 108, "Old way", () => UI.mode = 2, (*) => UISetMode(2))
    ; modifiers: title + sentence, then one row of chips under it
    SG.SetFont("s11 bold c" C_TEXT, "Segoe UI")
    P(pg, SG.Add("Text", "x204 y328 w492 h24", "Modifiers"))
    SG.SetFont("s9 norm c" C_MUTED, "Segoe UI")
    P(pg, SG.Add("Text", "x204 y352 w492 h20", "Click to turn on (gold). They get ticked before every game. It never turns one off."))
    names := []
    for n in ["NIGHTMARE", "ODDBALL", "INJURY PRONE", "CHRONIC INJURIES", "FOG"]
        if MOD_LABELS.Has(n)
            names.Push(n)
    for n in MOD_LABELS
        if !HasVal(names, n)
            names.Push(n)
    for i, n in names {
        UI.mods[n] := false
        UIChip(pg, 204 + Mod(i - 1, 3) * 166, 380 + ((i - 1) // 3) * 38, 160, StrTitle(n), UIModOn.Bind(n), UIModToggle.Bind(n))
    }
    ly := 380 + ((names.Length + 2) // 3) * 38 + 4
    P(pg, SG.Add("Text", Format("x204 y{} w492 h1 Background{}", ly, C_LINE)))
    UIButton(pg, 204, ly + 14, 200, 36, "▶  Test a rejoin now", "secondary", RejoinNow)
    UIHint(pg, 416, ly + 14, 280, 36, "Watch it leave and join back one time.")
}

BuildDiscordPage() {
    pg := "discord"
    UITitle(pg, "Discord", "Get messages on Discord about how your farm is going.")
    SG.SetFont("s11 bold c" C_TEXT, "Segoe UI")
    P(pg, SG.Add("Text", "x204 y100 w492 h24", "Discord link"))
    SG.SetFont("s9 norm c" C_MUTED, "Segoe UI")
    P(pg, SG.Add("Text", "x204 y124 w492 h20", "Paste your Discord webhook link here. It stays hidden as dots."))
    SG.SetFont("s10 norm c" C_TEXT, "Segoe UI")
    SGC["Webhook"] := P(pg, SG.Add("Edit", "x204 y152 w416 h26 Password -E0x200 Background" C_EDIT))
    SGC["Webhook"].OnEvent("Change", UIChanged)
    UI.hookBtn := UIButton(pg, 626, 152, 70, 26, "Show", "secondary", UIToggleHook)
    UIButton(pg, 204, 190, 230, 34, "Copy from InformaalTask", "secondary", UseInformaalWebhook)
    UIButton(pg, 444, 190, 190, 34, "Send a test message", "secondary", TestPing)
    P(pg, SG.Add("Text", "x204 y240 w492 h1 Background" C_LINE))
    UIRow(pg, 252, "Message me every", "Get an update after this many games. 0 = no updates.`nIf it gets stuck you always get a message.")
    UIStepper(pg, 568, 264, "WebhookEvery", 1, 0, 100)
    UIRow(pg, 328, "Add a picture", "Each update shows a picture of the results screen.`nStuck messages show what the screen looked like.")
    UIChip(pg, 568, 340, 62, "On", () => UI.pic, (*) => (UI.pic := true, UIRepaintChips()))
    UIChip(pg, 634, 340, 62, "Off", () => !UI.pic, (*) => (UI.pic := false, UIRepaintChips()))
}

BuildFightPage() {
    pg := "fight"
    UITitle(pg, "Fight", "Your fight recording: " COMBAT_FILE)
    UIRow(pg, 100, "Fight timing", "Fight starts too late? Press +`nFight starts too early? Press −")
    UIStepper(pg, 568, 112, "Anchor", 0.5, 0, 120, 64, 1)
    UIRow(pg, 176, "Extra keys at the end", "If the recording ends before the game does, these keys get pressed again and again (like 3,1,2). Empty = just wait.")
    SG.SetFont("s10 norm c" C_TEXT, "Segoe UI")
    SGC["Overtime"] := P(pg, SG.Add("Edit", "x568 y188 w128 h26 Center -E0x200 Background" C_EDIT))
    SGC["Overtime"].OnEvent("Change", UIChanged)
}

BuildTimersPage() {
    pg := "timeouts"
    UITitle(pg, "Timers", "If something takes too long, the macro fixes it by rejoining. Times are in seconds.")
    rows := [["Loading a game", "Longest wait after pressing Retry.", "LoadT", 10, 10]
           , ["Max time for one game", "Longer than this = stuck, so it rejoins.`nMinutes:seconds - 1:30 means 1 min 30 sec.", "MissionT", 15, 30]
           , ["Joining back", "Longest a whole rejoin is allowed to take.", "RejoinT", 30, 30]
           , ["Stuck screen", "Same screen for this long = restart Roblox.", "StuckT", 10, 20]]
    for i, r in rows {
        y := 100 + (i - 1) * 76
        UIRow(pg, y, r[1], r[2])
        UIStepper(pg, 568, y + 12, r[3], r[4], r[5], 3600, 64, r[3] = "MissionT" ? -1 : 0)   ; -1 = show as m:ss
    }
}

; ---- building blocks -----------------------------------------------------
P(page, ctrl) {
    if (page = "")
        return ctrl
    if !UI.pages.Has(page)
        UI.pages[page] := []
    UI.pages[page].Push(ctrl)
    return ctrl
}

UITitle(pg, title, sub) {
    SG.SetFont("s17 bold c" C_TEXT, "Segoe UI")
    P(pg, SG.Add("Text", "x204 y20 w492 h36", title))
    SG.SetFont("s10 norm c" C_MUTED, "Segoe UI")
    P(pg, SG.Add("Text", "x204 y58 w492 h40", sub))
}

; One setting: big name + plain sentence on the left, a line underneath. Control goes on the right.
UIRow(pg, y, title, desc) {
    SG.SetFont("s11 bold c" C_TEXT, "Segoe UI")
    P(pg, SG.Add("Text", Format("x204 y{} w350 h24", y), title))
    SG.SetFont("s9 norm c" C_MUTED, "Segoe UI")
    P(pg, SG.Add("Text", Format("x204 y{} w350 h40", y + 24), desc))
    P(pg, SG.Add("Text", Format("x204 y{} w492 h1 Background{}", y + 68, C_LINE)))
}

UIHint(pg, x, y, w, h, text) {
    SG.SetFont("s9 norm c" C_MUTED, "Segoe UI")
    return P(pg, SG.Add("Text", Format("x{} y{} w{} h{} {}", x, y, w, h, h <= 36 ? "+0x200" : ""), text))
}

UITile(pg, x, y, label, size, color) {
    SG.SetFont(size " bold c" color, "Segoe UI")
    v := P(pg, SG.Add("Text", Format("x{} y{} w114 h54 Center +0x200 Background{}", x, y, C_CARD), "0"))
    SG.SetFont("s8 norm c" C_MUTED, "Segoe UI")
    P(pg, SG.Add("Text", Format("x{} y{} w114 h28 Center Background{}", x, y + 54, C_CARD), StrUpper(label)))
    return v
}

UIButton(pg, x, y, w, h, text, kind, fn) {
    SG.SetFont("s10 bold c" (kind = "primary" ? "14171C" : C_TEXT), "Segoe UI")
    b := SG.Add("Text", Format("x{} y{} w{} h{} Center +0x200 Background{}", x, y, w, h, kind = "primary" ? C_GOLD : C_BTN), text)
    b.OnEvent("Click", fn)
    UI.btn[b.Hwnd] := {ctrl: b, kind: kind}
    return P(pg, b)
}

UIChip(pg, x, y, w, text, isOn, fn) {
    SG.SetFont("s9 bold c" C_MUTED, "Segoe UI")
    b := SG.Add("Text", Format("x{} y{} w{} h32 Center +0x200 Background{}", x, y, w, C_BTN), text)
    e := {ctrl: b, kind: "chip", on: isOn}
    b.OnEvent("Click", (*) => (fn(), UIPaint(e, true), UIApply()))
    UI.btn[b.Hwnd] := e
    UI.chips.Push(e)
    return P(pg, b)
}

; [−] [value] [+]   dec = decimals shown (Fight timing uses seconds with one decimal)
UIStepper(pg, x, y, key, step, lo, hi, w := 64, dec := 0) {
    UIButton(pg, x, y, 28, 30, "−", "secondary", UIStep.Bind(key, -step, lo, hi, dec))
    SG.SetFont("s11 norm c" C_TEXT, "Segoe UI")
    SGC[key] := P(pg, SG.Add("Edit", Format("x{} y{} w{} h30 Center -E0x200 {} Background{}", x + 32, y, w, dec ? "" : "Number", C_EDIT)))
    SGC[key].OnEvent("Change", UIChanged)
    UIButton(pg, x + 36 + w, y, 28, 30, "+", "secondary", UIStep.Bind(key, step, lo, hi, dec))
}

UIStep(key, d, lo, hi, dec, *) {
    cur := dec = -1 ? ParseMS(SGC[key].Value, lo) : NumF(SGC[key].Value, lo)
    v := Min(hi, Max(lo, cur + d))
    UI.filling := true
    SGC[key].Value := dec = -1 ? FmtMS(Round(v)) : dec ? Format("{:." dec "f}", v) : Round(v)
    UI.filling := false
    UIApply()
}

NumF(v, def) {
    v := Trim(StrReplace(v, ",", "."))
    return IsNumber(v) ? v + 0 : def
}

UIPaint(e, hover := false) {
    if (e.kind = "primary") {
        bg := hover ? C_GOLDH : C_GOLD, fg := "14171C"
    } else if (e.kind = "chip") {
        on := (e.on)()
        bg := on ? (hover ? C_GOLDH : C_GOLD) : (hover ? C_BTNH : C_BTN)
        fg := on ? "14171C" : C_MUTED
    } else {
        bg := hover ? C_BTNH : C_BTN, fg := C_TEXT
    }
    e.ctrl.Opt("+Background" bg)
    e.ctrl.SetFont("c" fg)
    e.ctrl.Redraw()
}

UIRepaintChips() {
    for e in UI.chips
        UIPaint(e, false)
}

; highlight whatever button the mouse is over
UIHoverTick() {
    if (!SG || !DllCall("IsWindowVisible", "Ptr", SG.Hwnd))
        return
    MouseGetPos(, , &win, &ctl, 2)
    h := (win = SG.Hwnd && ctl != "" && UI.btn.Has(ctl)) ? ctl : 0
    if (h = UI.hover)
        return
    if (UI.hover && UI.btn.Has(UI.hover))
        UIPaint(UI.btn[UI.hover], false)
    if h
        UIPaint(UI.btn[h], true)
    UI.hover := h
}

UIShowPage(name, *) {
    UI.page := name
    for pg, ctrls in UI.pages
        for c in ctrls
            c.Visible := (pg = name)
    for pg, n in UI.nav {
        sel := (pg = name)
        n.bar.Opt("+Background" (sel ? C_GOLD : C_SIDE))
        n.bar.Redraw()
        n.text.Opt("+Background" (sel ? C_CARD : C_SIDE))
        n.text.SetFont(sel ? "bold c" C_GOLD : "norm c" C_MUTED)
        n.text.Redraw()
    }
    UpdatePanel()
}

UISetMode(m) {
    UI.mode := m
    UIRepaintChips()
}

UIModOn(name) => UI.mods[name]
UIModToggle(name, *) => UI.mods[name] := !UI.mods[name]

UIToggleHook(*) {
    UI.hookShown := !UI.hookShown
    UIHookMask()
}

UIHookMask() {
    SendMessage(0xCC, UI.hookShown ? 0 : 0x25CF, 0, SGC["Webhook"])
    SGC["Webhook"].Redraw()
    UI.hookBtn.Value := UI.hookShown ? "Hide" : "Show"
}

; ---- home page live values -----------------------------------------------
UpdatePanel() {
    if (!SG || UI.page != "home" || !DllCall("IsWindowVisible", "Ptr", SG.Hwnd))
        return
    st := G.running ? (G.paused ? "PAUSED" : "FARMING") : "READY"
    UISet(UI.pill, "●  " st, st = "FARMING" ? C_GOOD : st = "PAUSED" ? C_GOLD : C_MUTED)
    UISet(UI.stateTxt, G.running ? G.state (G.forceRejoin ? "   ·   rejoin coming up" : "") : "Not running. Press Start (or F8).")
    UISet(UI.tiles["Games"], G.missions)
    UISet(UI.tiles["Wins"], G.wins)
    UISet(UI.tiles["Losses"], G.fails)
    UISet(UI.tiles["Rejoins"], G.rejoins)
    UISet(UI.tiles["Running for"], G.startTick && G.running ? FmtTime(A_TickCount - G.startTick) : "--:--")
    UISet(UI.tiles["This game"], G.hudAt ? FmtTime(A_TickCount - G.hudAt) : "--:--")
    UISet(UI.tiles["Last game"], G.lastMission)
    left := Max(REJOIN_EVERY - G.sinceRejoin, 0)
    UISet(UI.tiles["Next rejoin"], REJOIN_EVERY > 0 ? (left = 1 ? "1 game" : left " games") : "off")
}

UISet(ctrl, value, color := "") {
    if (ctrl.Value != String(value))
        ctrl.Value := value
    if (color != "" && (!UI.colors.Has(ctrl.Hwnd) || UI.colors[ctrl.Hwnd] != color)) {
        UI.colors[ctrl.Hwnd] := color
        ctrl.SetFont("c" color)
    }
}

PanelStart(*) {
    StartMacro()
    ActivateRoblox()      ; focus the game so the macro isn't held by this window
}

PanelTest(*) {
    ActivateRoblox()
    SetTimer(ShowDetection, -500)
}

; Save a picture of the panel window (used by --shot).
PanelShot(path) {
    WinGetPos(, , &w, &h, SG)
    sdc := DllCall("GetDC", "Ptr", 0, "Ptr")
    mdc := DllCall("CreateCompatibleDC", "Ptr", sdc, "Ptr")
    hbm := DllCall("CreateCompatibleBitmap", "Ptr", sdc, "Int", w, "Int", h, "Ptr")
    DllCall("SelectObject", "Ptr", mdc, "Ptr", hbm)
    DllCall("PrintWindow", "Ptr", SG.Hwnd, "Ptr", mdc, "UInt", 2)
    DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
    si := Buffer(24, 0)
    NumPut("UInt", 1, si)
    tok := 0
    DllCall("gdiplus\GdiplusStartup", "UPtr*", &tok, "Ptr", si, "Ptr", 0)
    pBmp := 0
    DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "Ptr", hbm, "Ptr", 0, "Ptr*", &pBmp)
    clsid := Buffer(16)
    DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsid)
    DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pBmp, "WStr", path, "Ptr", clsid, "Ptr", 0)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
    DllCall("DeleteObject", "Ptr", hbm)
    DllCall("DeleteDC", "Ptr", mdc)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", sdc)
}

; ---- load / save (automatic) ---------------------------------------------
FillSettings() {
    UI.filling := true
    SGC["RejoinEvery"].Value := REJOIN_EVERY
    SGC["MaxRejoin"].Value := MAX_REJOIN_TRIES
    SGC["Webhook"].Value := WEBHOOK
    SGC["WebhookEvery"].Value := WEBHOOK_EVERY
    SGC["Anchor"].Value := Format("{:.1f}", COMBAT_ANCHOR_MS / 1000)
    SGC["Overtime"].Value := OVERTIME_KEYS
    SGC["LoadT"].Value := LOAD_TIMEOUT_MS // 1000
    SGC["MissionT"].Value := FmtMS(MISSION_TIMEOUT_MS // 1000)
    UI.pic := WEBHOOK_PICTURE
    SGC["RejoinT"].Value := REJOIN_TIMEOUT_MS // 1000
    SGC["StuckT"].Value := STUCK_MS // 1000
    UI.mode := REJOIN_MODE = "recording" ? 2 : 1
    wanted := ModList()
    keys := []
    for name in UI.mods
        keys.Push(name)
    for name in keys
        UI.mods[name] := HasVal(wanted, name)
    UIRepaintChips()
    UI.hookShown := false
    UIHookMask()
    UI.filling := false
    SetMsg("Changes save by themselves.", true, C_MUTED)
}

SetMsg(text, ok := true, color := "") {
    SGC["Msg"].SetFont("c" (color != "" ? color : ok ? C_GOOD : C_BAD))
    SGC["Msg"].Value := text
}

UIChanged(*) {
    if UI.filling
        return
    UIApply()
}

; Read every control, apply it right away and save it.
UIApply() {
    global
    local url, mods, name, n, badLink
    url := Trim(SGC["Webhook"].Value)
    badLink := (url != "" && !RegExMatch(url, "i)^https://(ptb\.|canary\.)?discord(app)?\.com/api/webhooks/"))
    if !badLink
        WEBHOOK := url
    mods := ""
    for name in ["NIGHTMARE", "ODDBALL", "INJURY PRONE", "CHRONIC INJURIES", "FOG"]
        if (UI.mods.Has(name) && UI.mods[name])
            mods .= (mods = "" ? "" : ", ") name
    for name, n in UI.mods
        if (n && !InStr(mods, name))
            mods .= (mods = "" ? "" : ", ") name
    for name in ModList()
        if !UI.mods.Has(name)
            mods .= (mods = "" ? "" : ", ") name
    REJOIN_EVERY       := Max(0, Num(SGC["RejoinEvery"].Value, REJOIN_EVERY))
    MAX_REJOIN_TRIES   := Max(1, Num(SGC["MaxRejoin"].Value, MAX_REJOIN_TRIES))
    WEBHOOK_EVERY      := Max(0, Num(SGC["WebhookEvery"].Value, WEBHOOK_EVERY))
    COMBAT_ANCHOR_MS   := Round(Max(0, NumF(SGC["Anchor"].Value, COMBAT_ANCHOR_MS / 1000)) * 1000)
    OVERTIME_KEYS      := Trim(SGC["Overtime"].Value)
    LOAD_TIMEOUT_MS    := Max(10, Num(SGC["LoadT"].Value, LOAD_TIMEOUT_MS // 1000)) * 1000
    MISSION_TIMEOUT_MS := Max(30, ParseMS(SGC["MissionT"].Value, MISSION_TIMEOUT_MS // 1000)) * 1000
    WEBHOOK_PICTURE    := UI.pic
    REJOIN_TIMEOUT_MS  := Max(30, Num(SGC["RejoinT"].Value, REJOIN_TIMEOUT_MS // 1000)) * 1000
    STUCK_MS           := Max(20, Num(SGC["StuckT"].Value, STUCK_MS // 1000)) * 1000
    REJOIN_MODE        := UI.mode = 2 ? "recording" : "smart"
    MOD_TARGETS        := mods
    SaveSettings()
    if badLink
        SetMsg("That Discord link doesn't look right yet - it starts with https://discord.com/api/webhooks/", false)
    else
        SetMsg("Saved ✓")
    UpdateOverlay()
}

UseInformaalWebhook(*) {
    url := ""
    path := A_ScriptDir "\Settings.txt"
    if !FileExist(path)
        path := A_ScriptDir "\..\Settings.txt"   ; InformaalTask's folder, one level up
    if FileExist(path) {
        Loop Read path {
            if RegExMatch(A_LoopReadLine, "^\s*Webhook\s*=\s*(\S+)", &m)
                url := m[1]
        }
    }
    if (url = "") {
        SetMsg("Couldn't find a Discord link in InformaalTask's settings.", false)
        return
    }
    SGC["Webhook"].Value := url
    UIApply()
    SetMsg("Copied ✓  Now press 'Send a test message'.")
}

TestPing(*) {
    url := Trim(SGC["Webhook"].Value)
    if (url = "") {
        SetMsg("Paste your Discord link first.", false)
        return
    }
    SetMsg("Sending...", true, C_MUTED)
    img := UI.pic ? SaveShot("test") : ""
    st := SendWebhook(url, "**" APP_NAME "** test message - it works!" (img != "" ? " Here's a picture of your screen." : ""), img)
    if (st >= 200 && st < 300)
        SetMsg("Message sent ✓  Check your Discord" (img != "" ? " - it has a picture." : "."))
    else
        SetMsg("Didn't work (" (st ? "error " st : "no internet?") "). Check the link.", false)
}

RejoinNow(*) {
    G.forceRejoin := true
    if G.running {
        SetMsg("OK - it will rejoin after this game ends.")
        UpdateOverlay()
        return
    }
    SG.Hide()
    StartMacro()
}
