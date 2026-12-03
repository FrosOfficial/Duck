#Requires AutoHotkey v2.0
; Only one Duck at a time - but only a normal start replaces a running one. Test runs
; (--shot, --test ...) start this same file and must never close the Duck you're using.
#SingleInstance Off
if !(A_Args.Length && SubStr(A_Args[1], 1, 2) = "--") {
    hidPrev := A_DetectHiddenWindows
    DetectHiddenWindows true
    for path in [A_ScriptFullPath, A_ScriptDir "\AOTR-Farm-V3-Fros.ahk"]     ; (V3 = this Duck before it was V4)
        for hwnd in WinGetList(path " ahk_class AutoHotkey")
            if (hwnd != A_ScriptHwnd) {
                try WinClose(hwnd)
                try WinWaitClose(hwnd, , 3)
            }
    DetectHiddenWindows hidPrev
}
FileEncoding "UTF-8"
SetWorkingDir A_ScriptDir
CoordMode "Mouse", "Screen"
SendMode "Input"

; ============================================================================
;  Duck V4 - input-only farming macro for Attack on Titan Revolution (V3 until 2026-12-03)
;
;  It only presses keys, moves/clicks the mouse and reads screen colours.
;  Nothing is injected into Roblox.
;
;  Setup : Roblox FULLSCREEN at 1920x1080. Close InformaalTask first.
;  Start : go to a "Mission Completed / Failed" screen (or be in a mission),
;          then press F8 (keys can be changed on the Keys tab).
;
;  Default keys: F8 = start   F6 = pause / resume   F7 = stop   F9 = show what it sees
;  F10 = settings window (saved to AOTR-Farm-V4-Fros.ini, overrides the defaults below)
; ============================================================================

; ------------------------- DEFAULT SETTINGS ---------------------------------
GAME_MODE          := "mission"            ; what to farm: "mission" or "raid"
RAID_FILE          := "Female Raid.txt"    ; raid recording - its bursts of E presses mark the cutscenes
RAID_FILE_DEFAULT  := RAID_FILE            ; the one Duck comes with ("Original" button on the Raids page)
RAID_TIMEOUT_MS    := 125000               ; a raid longer than this = stuck (125 s = 2:05) - each raid has its own (RAIDS limit)
RAID_SKIP_KEY      := "e"                  ; the key that skips a cutscene
RAID_NAME          := "FEMALE TITAN"       ; the raid it joins back into (a key of RAIDS below, ini RaidName)
RAID_DIFF          := "FREEDOM"            ; raid difficulty it makes sure is picked
RAID_MOD_TARGETS   := "ODDBALL, INJURY PRONE, CHRONIC INJURIES, FOG"            ; raid modifiers it ticks
RAID_OVERTIME_KEYS := ""                   ; raids: keys to tap if the raid recording ends first
BUILD_OK := Map("mission", "", "raid", "")  ; the build they said "Yes, I followed it" to, per mode (see BuildAsk)
LANG               := "auto"               ; panel + box language: auto (= Windows), en, fil, es, pt, id
LANG_LIST := [["auto", "Auto (Windows language)"], ["en", "English"], ["fil", "Filipino"], ["es", "Español"]
            , ["pt", "Português"], ["id", "Bahasa Indonesia"], ["fr", "Français"], ["ar", "العربية (Arabic)"]]
RAID_CUT_MS        := 1000                 ; ability bar gone this long = a cutscene started
RAID_BACK_MS       := 800                  ; ability bar back this long = the next round started
RAID_EARLY_MS      := 5000                 ; a cutscene this soon after a round started = still the same cutscene
CUT_SKIP_SEEN      := false                ; (set by SkipCutscene: was the SKIP box seen = a real cutscene)
RAID_ROUND_WAIT    := "0, 0, 0"            ; seconds to wait when each raid round starts, before its first key (ini RaidRoundWait)
RAID_SKILLS        := "5 > 2! | 2!@1:15, 1@5, 3@5 | 2!, 1, 3"   ; per raid round (| between rounds): press the first READY
                                           ;   skill in the list (read from the skill bar). "5 > 2" = play the recording up
                                           ;   to its last 5 first, then skills. "1@5" = key 1 only from 5 s into the round.
                                           ;   "2!@1:15" = key 2 once, only if the round is still going at 1:15 on the raid
                                           ;   clock (from when round 1 started - the game time in Duck's box).
                                           ;   "2!" = press 2 ONCE: as soon as it has gone dark, never again that round.
                                           ;   Empty = just play the recording (ini RaidSkills)
; The raids you can pick on the Raids page ("Which raid", ini RaidName). Each one keeps its own
; recording, max time, modifiers, extra keys, skills, round waits and replays in the ini (keys start
; with `key`; "" = the old key names, so older ini files still work). The RAID_* settings above always
; hold the picked raid's values (LoadRaidSet).
;   diff    = the difficulty it picks. dir = which arrow gets there from where the game starts
;             (FREEDOM, the hardest): 1 = right first, -1 = left first
;   order   = its modifiers, top to bottom as the game lists them (the Raids page shows these)
;   locked  = always on in that difficulty: never clicked (shown locked)
RAIDS := Map(
    "FEMALE TITAN", {name: "Female Titan", key: "", diff: "FREEDOM", grade: "S-", dir: 1, file: "Female Raid.txt", limit: 125000
        , mods: "ODDBALL, INJURY PRONE, CHRONIC INJURIES, FOG", overtime: ""   ; (the ODDBALL build: Oddball ticked by default)
        , skills: "", wait: "0, 0, 0", replay: "1, 1, 1"   ; Female Raid.txt = the December 2026 recording
        , order: ["NO MEMORIES", "ODDBALL", "INJURY PRONE", "CHRONIC INJURIES", "FOG", "GLASS CANNON", "TIME TRIAL", "FATIGUE"]
        , locked: ["FATIGUE"]},
    ; Colossal: ABERRANT is one step left of FREEDOM. Phase 1 waits 0.6 s, then the recording (3 first).
    ; Phase 2 goes straight in: -0.3 skips the 0.3 s before its first W, and back = the ability bar
    ; only has to be back 0.3 s after the cutscene (not RAID_BACK_MS 0.8 s) to count as started.
    ; grade = the "(A GRADE)" after the name: red names (ABERRANT) read as junk like "APFPPANT", the grade reads fine
    "COLOSSAL TITAN", {name: "Colossal Titan", key: "Colossal", diff: "ABERRANT", grade: "A", dir: -1, file: "Colossal Raid.txt", limit: 70000
        , mods: "NIGHTMARE, INJURY PRONE, CHRONIC INJURIES, FOG, TIME TRIAL, EVOLUTION, SIMPLE", overtime: ""
        , skills: "", wait: "0.6, -0.3", replay: "", back: 300
        , order: ["NO PERKS", "NO SKILLS", "NO MEMORIES", "NIGHTMARE", "ODDBALL", "INJURY PRONE", "CHRONIC INJURIES"
                , "FOG", "GLASS CANNON", "TIME TRIAL", "FATIGUE", "EVOLUTION", "BORING", "SIMPLE"]
        , locked: []})
; Female Titan has two builds (Raids page, "Which build"): With ODDBALL (the entry above) and No ODDBALL
; (below) - each with its own recording, modifiers, max time... (ini keys start with "NoOddball").
; The No ODDBALL recording (vince's, keys remapped) plays straight through as recorded (asis).
RAID_BUILD         := "oddball"            ; "oddball" or "nooddball" (ini RaidBuild) - Female Titan only
RAIDS["FEMALE TITAN"].nooddball := {name: "Female Titan", key: "NoOddball", diff: "FREEDOM", grade: "S-", dir: 1
    , file: "Female Raid (No Oddball).txt", limit: 90000, asis: true
    , mods: "INJURY PRONE, CHRONIC INJURIES, FOG", overtime: "", skills: "", wait: "0, 0, 0", replay: "1, 1, 1"
    , order: RAIDS["FEMALE TITAN"].order, locked: RAIDS["FEMALE TITAN"].locked}   ; (Oddball unticked by default)
RaidSet() {
    r := RAIDS.Has(RAID_NAME) ? RAIDS[RAID_NAME] : RAIDS["FEMALE TITAN"]
    return RAID_BUILD = "nooddball" && r.HasOwnProp("nooddball") ? r.nooddball : r
}
; "Female Titan" / "Female Titan (No ODDBALL)" / "Colossal Titan" - for the box, toasts, Discord
RaidTitle() => StrTitle(RAID_NAME) (RAIDS.Has(RAID_NAME) && RAIDS[RAID_NAME].HasOwnProp("nooddball")
    ? (RaidSet().key = "NoOddball" ? " (No ODDBALL)" : " (ODDBALL)") : "")
; The recording being used right now: {custom: true/false, name: "Female Raid.txt"}
RecInfo() {
    raid := IsRaid()
    f := raid ? RAID_FILE : COMBAT_FILE
    SplitPath(RecPath(f), &name)
    return {custom: raid ? RaidCustom() : COMBAT_FILE != MISSION_BUILDS[MISSION_BUILD].file, name: name}
}
RecText() => (ri := RecInfo(), (ri.custom ? Lng("Custom recording") : Lng("Original recording")) "  ·  " ri.name)
; Is the picked raid's difficulty showing? txt = what the text reader saw ("FREEDOM (S- GRADE)").
; The name, or its grade: "(A GRADE)" but not "(A+ GRADE)" / "(A- GRADE)".
RaidDiffShowing(txt) {
    if InStr(NameKey(txt), NameKey(RAID_DIFF))
        return true
    g := RaidSet().grade
    return g != "" && RegExMatch(StrUpper(txt), "\(\s*\Q" g "\E\s*GRADE")
}
KS                 := {n: 0, off: 0, first: [], t0: 0, late: 0}   ; presses of the recording being played (for the log)
SKILLW             := {ref: Map(), hold: Map()}   ; skill bar: brightest seen per slot (= ready), and "not ready until"
RAID_REPLAY        := "0, 1, 1"            ; per raid round: 1 = play its keys again if they run out before the round ends,
                                           ;   0 = press nothing more, just wait for the cutscene (ini RaidReplay)
CHEST_TRIES        := 3                    ; raid chests: presses of OPEN on a chest that didn't open, then it gives up on it
CHEST_WATCH        := false                ; true while the raid's end clicks play: stop them at the CHESTS screen
SKIP_WATCH         := false                ; true while a custom raid recording plays: skip cutscenes on the side
DRY_RUN            := false                ; tests only: no keys / mouse are sent
LOG_DIR            := A_ScriptDir "\debug"   ; debug\log.txt (tests point it elsewhere)
COMBAT_FILE        := "Outskirts Mission.txt"  ; the Outskirts fight recording (copy of "NEW BETTER 40 seconds.txt")
COMBAT_ANCHOR_MS   := 18000                ; time in COMBAT_FILE when the ability bar appeared (first fight input is at 18.5 s)
PLACE_ID           := "13379208636"        ; Attack on Titan Revolution - used to launch the game directly
ROBLOX_EXE         := ""                   ; the RobloxPlayerBeta.exe last seen running (to start it again directly)
TOUR_DONE          := false                ; the quick tour was read to the end (ini TourDone)
TOUR_VERSION       := 2                    ; ini TourDone below this = show the tour once more (2 = "Is Duck allowed?" pages)
VIP_CODE           := ""                   ; your VIP server code: typed in VIP SERVERS on the title menu when joining back
REJOIN_EVERY       := 15                   ; safety rejoin after this many missions (0 = only when stuck)
REJOIN_LAST        := 15                   ; the number the Rejoin page shows while rejoining is switched off
MAX_REJOIN_TRIES   := 3                    ; stop after this many rejoins in a row that don't reach a mission
STOP_ON_FAILS      := true                 ; false = never stop: keeps joining back however many tries fail
RETRY_X            := 1166                 ; Retry button on the results screen
RETRY_Y            := 846
RES_SHIFTS         := [0, -27]              ; results panel heights: normal, and 27 px up when a HEAL button shows under it
RES_DY             := 0                    ; how far up the results panel was last seen (Detect sets it)
LOAD_TIMEOUT_MS    := 60000                ; after Retry, the ability bar must show within this
REJOIN_TIMEOUT_MS  := 180000               ; a whole rejoin must reach the ability bar within this
MISSION_TIMEOUT_MS := 65000                ; a game longer than this = stuck, so it rejoins (65 s = 1:05) - each build has its own
; The Outskirts builds you can pick on the Missions page ("Which build", ini MissionBuild). Each one
; keeps its own recording, fight timing and max time in the ini (keys start with `key`; "" = the
; old key names, so older ini files still work). COMBAT_FILE / COMBAT_ANCHOR_MS / MISSION_TIMEOUT_MS
; always hold the picked build's values.
MISSION_BUILD      := "divine"
MISSION_BUILDS     := Map(
    "divine",   {name: "Divine", key: "", file: "Outskirts Mission.txt", anchor: 18000, limit: 65000},
    ; the old macro (Crnersmacr.txt, V1): the bar showed at 21.5 s, its games ran ~1:50-2:00
    "nodivine", {name: "No Divine", key: "NoDivine", file: "Outskirts Mission (No Divine).txt", anchor: 21500, limit: 90000})
CHECK_EVERY_MS     := 250                  ; how often to look at the screen during a fight
OVERTIME_KEYS      := ""                   ; keys to tap if the fight recording ends first, e.g. "3,1,2"
OVERTIME_EVERY_MS  := 1500
WEBHOOK            := ""                   ; optional Discord webhook URL for status pings
WEBHOOK_EVERY      := 5                    ; ping every N missions (problems always ping)
WEBHOOK_PICTURE    := true                 ; attach a screenshot of the results screen to Discord messages
DISCORD_HIDE       := ""                   ; parts of the Discord updates someone unticked ("times,server") - ini DiscordHide
; The parts of an update (Discord page > What updates show). PC stats and the picture are their own
; settings (PC_STATS, WEBHOOK_PICTURE) and show up in the same list.
D_PARTS := [["times", "Time + when it started"], ["farming", "Farming (mode, raid, build)"], ["recording", "Recording (original or custom)"]
    , ["modifiers", "Modifiers"], ["games", "Games + win rate"], ["runtime", "Run time"], ["perhour", "Games / hour"]
    , ["macrotimer", "Macro timer (last game)"], ["average", "Average / fastest game"], ["completed", "Game's own time (completed)"]
    , ["rejoins", "Rejoins"], ["server", "Server (VIP / normal)"], ["pc", "PC stats"], ["rewards", "Rewards since Start"]
    , ["picture", "Picture of the screen"]]
PC_STATS           := true                 ; show CPU / GPU / memory / temperatures in Discord updates
HOT_C              := 90                   ; Discord warning when the CPU or GPU gets this hot (C). 0 = off
MOD_TARGETS        := "NIGHTMARE, ODDBALL, INJURY PRONE, CHRONIC INJURIES, FOG"  ; smart rejoin ticks these if empty
; Always on in FREEDOM and can't be unticked, so the macro never clicks them (shown locked on the panel)
MODS_LOCKED        := Map("mission", ["FATIGUE", "EVOLUTION"], "raid", ["FATIGUE"])
STUCK_MS           := 60000                ; smart rejoin: same screen this long = restart Roblox
STOP_AFTER_GAMES   := 0                    ; stop by itself after this many games (0 = never)
STOP_AT            := "08:00"              ; stop by itself at this time of day (24h)...
STOP_AT_ON         := false                ; ...but only when this is true
TT_AUTO            := false                ; Time Trial page: tick TIME TRIAL by itself once games are fast enough
TT_UNDER           := 90                   ;   "fast" = the game's own TIME TAKEN is under this many seconds
TT_NEED            := 8                    ;   this many fast games...
TT_OF              := 10                   ;   ...out of the last this many (it then rejoins once to tick it)
OV_VIEW            := "full"               ; the small box: "full", "small" (a tab on the screen edge) or "hidden"
RUN_ADMIN          := false                ; start again as administrator (Windows asks first)
BOT_TOKEN          := ""                   ; Discord bot token (Discord control page) - secret, never shown
BOT_CHANNEL        := ""                   ; the channel it reads commands from
BOT_ON             := false                ; read commands like !stop from that channel
DISCORD_API        := "https://discord.com/api/v10"
BOT_UA             := "DiscordBot (https://discord.com, 3.0)"
KEYS := Map("start", "F8", "pause", "F6", "stop", "F7", "check", "F9", "panel", "F10", "hide", "F5", "quit", "F12")   ; changeable on the Keys tab
; What each key does (the Keys tab lets you change them).
KEY_ACTIONS := [["start", "Start farming", "Starts the macro from anywhere."]
              , ["pause", "Pause / resume", "Stops pressing keys until you press it again."]
              , ["stop", "Stop", "Stops farming, or a test rejoin."]
              , ["check", "Vision check", "Previews what the bot detects on screen right now."]
              , ["panel", "Open this window", "Opens this window."]
              , ["hide", "Show / hide the box", "Each press: box, tucked to the side, hidden."]
              , ["quit", "Close Duck", "Closes Duck completely, like Exit in the tray menu."]]
HLOG := {items: [], seq: 0}               ; Home's Live Log: what happened while farming, newest first (HomeLog)
; ----------------------------------------------------------------------------
INI_FILE := A_ScriptDir "\AOTR-Farm-V4-Fros.ini"
; V3 -> V4: the settings file was renamed with the script. The old one carries everything over once.
if (!FileExist(INI_FILE) && FileExist(A_ScriptDir "\AOTR-Farm-V3-Fros.ini"))
    try FileMove(A_ScriptDir "\AOTR-Farm-V3-Fros.ini", INI_FILE)
LoadSettings()
; App page > Run as administrator: start again with admin rights (Windows asks first).
; Said no? Then it just keeps going without.
if (RUN_ADMIN && !A_IsAdmin && !A_Args.Length) {
    try {
        Run('*RunAs "' A_AhkPath '" /restart "' A_ScriptFullPath '"')
        ExitApp
    }
}
; Discord control: what the bot is doing
TOASTW := {gui: "", t0: 0, until: 0, x: 0, y: 0}       ; the message card at the top (Toast)
BOT := {typing: "", req: "", key: "", last: "", primed: false, next: 0, sent: 0, state: "", shown: "", pending: [], noContent: false}

#Include AOTR-Screens.ahk
#Include AOTR-Lang.ahk

; Where the smart rejoin clicks on each screen (1920x1080, from your recording).
BTN := {slotA: [625, 690], lobbyHeal: [82, 799], titlePlay: [967, 608], lobbyTile: [804, 545], lobbyPlay: [1620, 879]
      , missions: [416, 659], outskirts: [1306, 677], create: [973, 865], modifiers: [973, 865]
      , back: [944, 866], start: [1119, 860], modScroll: [739, 794]
      , raids: [784, 630], raidCreate: [882, 870], raidBack: [697, 870], raidStart: [1676, 1007]
      , diffRight: [1083, 483], diffLeft: [497, 483]}
; the raid list on the right of the raid menu
RAID_SPOTS := Map("ATTACK TITAN", [1326, 410], "ARMORED TITAN", [1326, 550], "FEMALE TITAN", [1326, 690], "COLOSSAL TITAN", [1326, 828])
MOD_BOX_X := 623        ; x of the modifier tick boxes
MOD_ROW_MIN := 500      ; a box is fully visible (clickable) between these y values
MOD_ROW_MAX := 808
MOD_TEXT_DY := 10       ; a name's middle (as the text reader sees it) to its tick box's middle
REWARD_SIGS := [
      ["EXP", "23,24,24;24,24,24;24,25,23;24,24,25;24,23,24;24,23,24;25,24,25;25,24,25;23,23,24;23,22,23;23,23,23;24,22,23;24,22,22;23,22,23;23,22,23;23,23,24;22,22,23;21,22,21;22,21,21;21,22,21;22,22,21;22,22,21;21,22,20;22,22,21;21,21,22;21,20,21;28,22,31;33,24,39;32,22,37;33,25,39;22,20,24;20,20,20;22,23,23;23,23,24;87,73,97;106,79,126;126,102,137;140,118,154;47,39,53;23,23,24;25,25,26;26,25,26;64,51,71;83,61,99;86,66,97;70,54,79;29,25,33;26,26,27"]
    , ["BLUE EXP", "24,24,24;24,23,24;24,24,25;24,24,27;24,24,25;24,24,25;24,24,23;25,24,25;23,22,24;22,23,22;23,23,23;23,22,23;23,23,23;23,23,23;22,23,23;23,23,23;21,22,22;22,22,21;22,22,21;21,22,21;22,22,20;22,22,20;22,22,21;22,21,21;20,21,19;20,21,19;22,26,29;24,32,40;24,30,37;26,32,39;20,23,25;21,20,19;22,25,20;23,25,20;59,71,80;81,102,125;104,120,142;117,132,153;40,52,57;23,24,21;23,30,21;23,30,22;43,57,60;61,83,97;66,85,97;54,72,82;24,34,29;25,30,22"]
    , ["GOLD", "24,25,24;24,24,25;24,24,24;24,24,25;24,24,25;24,24,26;24,23,24;24,24,24;22,23,22;23,23,23;23,24,23;42,41,41;54,54,52;31,30,29;23,22,22;22,23,23;21,21,22;22,22,22;85,84,81;165,164,160;171,169,159;135,131,117;36,34,31;22,22,21;20,21,20;39,38,34;162,157,145;137,131,117;124,114,84;164,151,114;91,76,37;21,20,22;23,25,22;70,66,46;149,138,98;116,106,77;126,109,67;125,101,38;104,76,29;23,24,19;24,31,21;56,48,29;109,84,34;96,80,27;152,138,70;95,68,21;69,49,18;24,30,21"]
    , ["GEMS", "24,25,25;24,24,24;24,24,24;24,23,25;23,24,24;25,24,24;25,24,25;24,24,24;23,23,21;23,23,23;22,23,23;22,23,24;23,23,24;41,44,46;30,31,32;23,23,23;22,21,21;22,22,22;22,21,21;29,30,34;45,71,107;88,123,143;44,60,64;22,22,23;21,20,20;21,20,20;20,20,21;56,66,87;119,145,170;66,106,148;77,87,95;21,20,20;25,21,25;24,22,24;43,51,57;58,129,159;102,153,176;68,119,163;51,64,83;25,21,24;28,23,30;27,23,31;94,104,124;90,136,169;98,146,173;44,97,151;30,43,73;27,23,30"]
    , ["PUMPKINS", "24,24,23;24,24,24;25,24,24;24,24,24;23,24,24;25,24,24;25,24,25;24,24,24;22,23,24;23,23,23;23,23,23;23,23,22;23,23,23;24,22,22;24,22,23;23,23,23;22,22,21;21,21,22;23,22,21;35,24,20;36,24,17;45,26,15;28,22,18;22,22,22;22,20,19;25,21,20;97,64,16;135,82,14;100,57,7;96,37,8;43,21,14;22,20,21;25,23,20;57,38,19;137,77,14;150,115,58;140,74,15;146,78,28;108,32,10;26,23,20;30,27,19;66,34,17;127,69,29;132,100,53;119,79,38;141,89,52;117,39,10;35,24,18"]
    , ["PERK_EPIC", "23,24,24;24,24,23;24,25,24;24,24,26;24,24,25;24,23,25;24,24,24;24,25,25;24,23,22;22,23,22;23,23,25;24,22,24;24,23,24;22,23,22;23,23,23;24,23,22;23,21,21;22,22,21;22,22,21;27,24,28;47,42,53;22,21,23;22,22,23;22,22,22;21,20,20;21,21,21;22,23,23;83,72,89;82,62,115;42,39,42;21,21,21;21,21,18;24,21,24;26,22,28;57,38,85;93,59,134;73,36,120;73,43,113;42,34,52;25,21,24;27,23,30;26,23,30;49,41,65;55,27,107;51,25,103;57,38,92;29,23,32;28,22,34"]
    , ["PERK_LEGENDARY", "24,24,26;25,24,25;24,24,24;23,24,24;24,24,25;23,25,25;24,24,24;25,23,24;24,23,22;23,23,23;22,23,24;24,24,22;26,26,24;24,23,24;23,23,24;23,23,24;21,21,21;21,22,21;29,28,26;68,63,60;113,107,79;73,70,66;29,29,26;20,22,22;20,20,19;21,21,20;82,78,71;129,113,77;152,136,59;147,128,86;77,69,61;22,21,18;24,24,19;26,25,21;77,71,61;140,105,40;170,142,52;150,118,33;81,74,64;24,24,20;29,27,21;31,26,18;70,57,39;133,83,24;166,95,19;141,88,21;76,59,40;31,26,20"]
    , ["SCROLL", "24,24,25;25,24,25;25,24,24;24,24,25;24,24,26;25,24,25;25,24,23;24,24,24;23,22,24;23,22,23;23,23,23;23,23,23;23,23,23;23,23,22;36,34,30;23,23,23;22,22,22;22,22,22;21,22,21;21,22,22;21,22,23;64,61,54;103,86,60;23,22,20;20,20,20;20,20,20;20,20,21;21,20,20;40,40,35;112,96,66;37,26,17;20,20,21;22,22,24;22,22,24;22,22,23;32,27,27;95,62,43;42,30,22;22,22,24;21,22,25;22,24,30;23,23,31;30,30,36;112,98,77;41,24,23;22,24,32;23,23,31;22,23,30"]
    , ["MASK", "23,24,23;24,24,24;24,24,25;23,24,24;23,24,24;24,24,24;25,24,25;24,24,25;23,23,21;23,23,22;23,23,22;23,23,22;22,23,23;22,22,24;23,23,23;23,23,23;21,21,21;22,21,20;24,21,19;21,21,22;20,22,21;21,20,21;21,20,20;21,21,21;21,21,22;26,22,18;38,18,11;25,13,13;19,16,15;11,10,8;10,10,9;20,20,20;22,22,25;23,20,22;25,18,18;30,14,9;23,7,5;17,17,19;17,15,17;22,22,24;23,24,31;24,22,30;31,10,11;55,23,10;36,14,10;7,4,5;16,16,23;24,24,31"]
    , ["EXP", "26,24,21;25,24,22;25,23,22;24,24,23;24,23,23;24,24,24;25,24,23;26,24,21;25,22,23;25,23,23;25,23,24;23,23,23;22,22,22;23,23,23;24,24,24;24,24,23;22,20,21;21,22,22;22,22,22;22,22,22;22,22,22;22,22,22;23,22,22;22,22,21;23,20,22;19,22,20;25,22,30;33,25,40;31,23,37;33,26,39;24,20,29;20,21,20;25,22,24;23,22,23;67,54,76;110,81,126;130,105,141;135,112,145;63,52,73;23,23,24;27,24,27;26,25,25;49,43,59;85,64,98;84,68,99;74,59,87;31,28,36;25,26,27"]
    , ["GOLD", "26,24,21;26,24,23;24,24,22;24,24,22;26,24,23;25,24,23;25,24,22;25,24,22;25,23,23;24,23,24;23,23,23;33,32,33;61,57,58;40,38,37;23,24,22;23,24,22;23,22,22;22,22,20;55,53,50;153,151,148;172,168,161;156,149,139;60,55,44;23,22,21;21,21,20;22,22,18;138,134,122;148,143,128;121,114,86;159,147,112;125,111,67;26,24,15;22,24,21;35,34,24;152,140,107;120,110,80;125,114,77;116,95,37;122,92,34;36,34,19;24,29,22;32,36,21;110,89,41;86,63,18;148,134,70;118,91,35;77,49,14;31,33,21"]
    , ["PUMPKINS", "25,24,24;24,23,23;24,24,23;25,23,24;25,24,25;24,24,24;24,25,22;25,25,21;23,23,22;23,23,24;23,23,22;23,23,24;23,23,22;25,24,23;24,24,22;23,23,22;22,22,21;22,22,23;25,21,21;35,27,20;33,23,17;44,26,19;34,23,19;21,23,20;21,21,20;23,21,18;83,57,17;134,82,15;109,62,10;94,37,6;55,24,10;21,21,19;24,23,21;40,30,14;133,75,18;148,113,57;145,82,19;148,81,31;119,37,10;29,22,16;29,27,20;49,31,18;120,58,20;139,103,55;121,81,36;137,90,53;124,46,15;36,24,14"]
    , ["PERK_EPIC", "24,25,24;24,24,22;25,23,22;24,23,23;25,24,23;25,25,23;24,24,23;24,23,21;23,23,22;23,24,21;23,23,22;23,23,24;22,23,23;23,23,23;23,23,25;23,23,23;21,21,21;22,22,20;22,22,21;23,23,24;49,42,55;22,22,21;23,22,21;22,21,21;21,21,22;20,20,20;21,20,22;68,62,78;85,61,118;53,45,57;22,20,21;21,21,21;23,22,24;23,22,26;47,38,71;93,64,128;72,33,121;75,42,114;50,38,62;23,22,24;27,23,30;27,23,30;40,33,54;56,29,105;54,29,104;57,37,100;31,23,38;27,23,30"]
    , ["FRAGMENT", "25,24,23;25,24,26;24,24,26;25,24,26;24,24,26;23,24,26;24,23,27;23,24,27;23,23,23;23,23,23;23,23,22;25,23,22;24,24,24;24,23,23;23,23,21;23,23,22;22,21,22;22,21,21;22,22,22;23,21,22;25,22,22;38,29,27;22,23,21;22,22,22;21,20,20;21,20,21;23,21,20;51,26,25;56,30,26;100,52,50;32,23,22;21,21,21;24,22,24;25,22,23;40,22,24;117,39,37;115,25,21;140,61,58;67,41,40;23,23,21;28,25,30;32,24,28;94,32,40;125,19,27;120,17,15;102,50,47;33,25,30;27,24,30"]
    , ["GOLD", "26,24,23;23,25,22;24,24,23;25,24,23;25,24,22;25,25,23;25,24,23;25,24,23;24,23,23;22,24,24;23,23,23;37,36,37;59,58,59;35,34,34;24,24,24;25,23,25;22,22,21;23,22,22;70,68,65;161,159,153;171,170,161;146,143,129;48,43,36;23,22,21;22,21,21;27,25,22;152,148,136;141,138,121;119,114,87;163,152,114;108,93,48;23,21,18;23,25,20;46,45,32;153,141,102;119,107,78;124,111,73;120,98,36;114,85,31;29,27,19;24,30,21;40,39,24;113,86,43;89,70,20;152,138,73;106,79,25;73,49,17;28,31,22"]
    , ["PERK_MYTHICAL", "23,24,24;24,24,23;25,24,24;24,25,23;24,24,22;24,24,22;24,24,23;24,25,23;24,22,22;23,23,23;23,23,23;24,22,23;24,23,23;23,23,22;23,23,23;23,23,21;22,21,20;23,21,22;27,23,24;36,29,31;80,50,56;38,27,28;28,25,24;23,21,22;23,20,19;23,21,21;52,36,37;102,36,41;136,38,39;106,34,38;41,28,35;22,21,20;26,19,19;26,19,18;59,32,28;119,19,17;137,38,31;118,19,21;64,34,32;26,20,19;29,18,18;31,18,18;83,42,36;141,49,42;141,42,35;125,24,20;73,33,29;31,17,17"]
    , ["SERUM", "26,24,23;24,24,22;23,24,22;24,25,22;23,24,22;22,24,22;24,24,22;24,24,23;22,22,22;24,23,24;24,23,23;23,23,21;22,23,21;23,23,23;23,23,24;23,23,24;20,22,22;24,19,21;27,21,18;25,21,21;22,22,21;22,22,22;22,21,22;22,21,22;20,22,19;21,20,20;24,17,17;47,20,11;23,20,18;21,20,19;21,20,19;21,20,19;26,19,18;25,19,17;27,17,17;31,13,10;49,14,12;28,18,17;27,18,18;25,18,18;32,17,16;30,17,17;31,17,17;31,17,16;70,15,10;48,15,13;31,17,17;30,17,17"]
    , ["GEMS", "24,24,23;24,24,23;24,24,23;24,24,23;24,24,23;24,24,23;24,24,23;24,24,23;23,23,23;23,23,23;23,23,23;23,23,23;23,24,25;45,48,49;25,25,26;23,23,23;21,21,21;21,21,21;21,21,21;34,36,40;45,75,112;93,127,146;30,43,48;21,21,21;19,19,20;19,19,20;20,20,21;67,80,102;119,142,169;74,112,153;65,75,80;20,20,20;22,19,24;22,19,24;49,62,70;62,133,166;100,151,172;67,116,161;42,52,70;22,20,24;25,22,29;26,22,30;100,111,132;91,138,171;92,142,171;36,86,140;31,39,67;26,21,29"]
    , ["EXP", "26,25,21;25,24,24;24,23,24;25,24,24;25,24,25;25,24,25;24,24,22;25,24,22;24,24,23;23,23,24;23,22,25;23,23,24;23,24,24;23,24,24;23,22,23;22,23,23;22,22,22;22,22,22;22,22,22;22,22,23;22,22,21;22,22,21;22,22,21;22,22,23;21,20,21;21,20,21;26,21,28;34,24,39;31,21,36;33,23,38;25,20,25;22,21,20;23,22,23;23,22,24;70,55,77;104,76,120;124,98,136;136,111,146;48,38,55;24,22,22;27,26,27;26,26,26;53,42,60;82,60,97;83,63,96;71,52,82;31,24,35;27,26,25"]
    , ["PUMPKINS", "25,24,24;25,23,22;24,24,24;25,25,25;24,24,25;24,24,25;24,24,24;26,24,23;24,22,22;23,23,24;24,24,23;24,24,23;23,24,23;24,23,22;24,23,23;24,24,24;23,22,21;23,22,21;22,21,21;33,25,18;33,23,16;41,25,16;32,23,18;23,22,21;20,21,22;23,21,19;79,58,22;127,84,17;103,60,8;84,35,6;55,22,9;20,21,18;25,23,20;38,29,21;125,70,19;144,112,55;138,80,20;140,75,32;113,29,7;31,21,14;30,27,21;44,30,21;113,53,22;134,103,60;117,80,39;131,89,56;114,40,16;37,24,15"]
    , ["PERK_EPIC", "26,24,23;26,23,23;25,23,24;25,23,24;25,24,23;24,23,22;24,25,22;24,25,22;25,22,24;23,23,23;23,23,23;24,23,23;24,24,25;23,23,24;24,23,21;23,24,24;23,21,22;22,22,23;22,21,24;23,23,25;60,55,65;22,22,23;21,22,24;21,22,23;22,20,20;21,21,21;21,20,24;68,63,71;89,64,120;51,44,54;22,20,20;21,20,21;23,21,24;24,21,26;48,32,71;89,56,121;70,28,114;73,33,114;47,36,64;24,21,25;27,22,29;27,22,30;40,34,51;52,22,99;52,21,96;56,28,101;32,25,37;27,22,30"]
    , ["PERK_LEGENDARY", "26,24,23;24,24,22;25,24,22;25,24,23;25,24,23;25,24,23;24,24,22;24,24,22;24,24,23;23,23,23;23,23,23;24,24,24;27,27,26;24,24,24;23,23,22;23,23,22;23,22,21;24,21,22;31,30,28;76,75,69;106,104,82;70,68,61;26,26,23;22,21,20;21,20,19;22,22,21;93,88,78;129,118,79;148,139,69;144,129,86;61,57,47;20,20,20;25,23,19;30,26,22;85,79,67;140,112,42;166,143,53;138,111,38;69,66,53;27,24,18;31,27,19;31,27,19;76,64,45;132,86,27;157,94,21;124,81,22;65,52,33;31,27,19"]
    , ["SLIME", "25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;23,22,22;22,21,21;23,22,22;49,48,48;75,75,74;44,43,43;22,22,22;23,22,22;22,20,20;21,20,20;79,78,78;169,169,168;175,175,174;162,165,164;64,65,63;22,20,20;26,18,18;32,26,26;152,155,156;162,170,171;164,172,172;136,156,164;109,127,134;27,21,21;31,16,16;48,36,35;164,168,169;140,162,166;118,149,160;86,127,149;122,107,134;36,24,25"]
    , ["GREEN FRAGMENT", "25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;23,22,22;23,22,22;22,21,21;23,22,22;23,22,22;25,27,25;22,22,22;22,22,22;22,21,21;22,21,21;22,27,23;19,83,40;35,109,67;56,92,72;35,41,38;21,20,20;25,22,24;25,23,24;24,79,35;21,116,47;24,120,66;53,117,85;40,46,44;25,22,24;30,24,30;30,25,31;33,44,37;34,79,46;27,114,55;27,73,46;30,25,30;30,25,30"]
    , ["PARCHMENT", "25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;23,22,22;22,21,21;23,22,22;29,27,26;23,22,22;33,30,26;23,22,22;23,22,22;22,21,20;21,20,20;31,29,26;101,90,78;123,110,95;117,96,74;28,25,23;22,21,20;25,23,20;26,23,20;40,38,32;135,121,101;151,138,114;116,105,84;26,23,20;25,23,20;30,27,20;31,27,20;58,54,45;154,143,124;153,140,115;129,108,79;36,31,23;30,27,20"]
    , ["SLIME", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;21,21,21;21,21,21;34,34,34;103,103,103;123,123,122;76,76,75;23,23,23;21,21,21;21,20,20;24,23,23;128,130,131;173,173,174;173,174,174;158,165,168;70,73,74;21,20,20;26,18,18;55,50,50;166,170,171;157,168,170;152,166,169;123,150,160;100,112,122;26,19,19;32,16,16;62,52,52;140,154,163;108,143,157;78,124,147;54,102,136;103,85,114;33,18,18"]
    , ["PARCHMENT", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;21,21,21;21,21,21;23,23,22;38,37,35;36,36,35;44,38,32;22,22,21;21,21,21;21,21,20;21,21,20;40,36,31;107,92,79;134,118,99;109,91,68;22,22,20;21,20,20;26,24,20;26,24,20;60,56,48;149,136,114;153,141,117;95,86,70;26,24,20;26,24,20;31,27,20;31,28,20;74,69,58;145,132,113;153,142,116;126,105,74;33,29,21;31,28,20"]]
; Female Titan raid rewards: [name, rarity (bottom strip colour, "" = any), 8x6 icon grid]
; made by raidsigs2.py from your raid results (debug\rewards) and the raid's DROPS table
; 2026-11-19: Counter Guard (gold creature, Mythical red strip) and the raid's Body fragment (yellow
; crystal, fragment frame - FragmentKind tells its colour), each from 3 copies in debug\rewards.
RAID_SIGS := [
      ["RAID_RING", "purple", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,22,22;23,22,22;22,22,22;25,24,24;34,32,30;24,24,23;22,22,22;22,22,22;21,20,20;22,20,21;22,21,21;75,61,51;82,64,52;69,56,47;21,20,20;22,21,21;23,21,24;24,22,25;29,25,26;83,65,54;25,23,25;74,56,45;26,24,26;24,22,25;26,22,30;27,23,30;28,24,30;80,61,52;98,84,72;77,59,50;27,23,30;27,23,30"]
    , ["RAID_ATTIRE", "purple", "24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;25,24,23;24,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;23,22,21;48,30,16;40,23,13;37,24,16;37,26,17;23,20,19;22,22,22;22,21,21;21,20,20;27,22,19;30,17,10;31,14,6;32,19,11;21,19,18;21,20,20;23,21,24;23,21,24;23,22,25;39,23,14;43,24,10;27,18,14;23,22,24;23,21,24;26,22,30;26,22,30;27,23,30;25,15,10;22,10,2;20,13,14;27,23,30;27,23,30"]
    , ["RAID_HOODIE", "gold", "24,24,24;24,24,24;24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,21,20;39,38,38;80,78,74;86,83,76;74,71,64;82,80,73;63,62,59;21,20,20;25,23,20;76,75,68;165,156,138;171,164,146;171,164,144;167,159,142;132,126,110;24,23,20;30,27,20;80,76,65;172,165,148;174,172,160;174,170,159;173,167,151;135,128,112;30,27,20"]
    , ["RAID_SURGE", "gold", "25,25,25;24,24,24;24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;24,23,28;27,22,35;45,35,52;22,21,22;23,22,26;22,22,22;21,21,20;21,20,20;34,28,44;51,36,67;50,35,66;29,24,46;28,25,36;21,21,21;25,23,21;24,23,20;33,28,37;34,29,41;45,35,67;44,35,58;45,28,60;23,22,20;30,27,20;30,26,21;35,27,33;49,38,54;59,44,70;51,27,62;44,23,59;29,25,24"]
    , ["RAID_PONCHO", "purple", "25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;25,24,24;26,24,24;25,24,24;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;23,22,22;23,22,22;27,24,22;27,24,22;33,28,24;24,22,21;22,22,21;23,22,22;21,20,20;27,24,22;47,26,14;30,14,7;22,10,5;21,11,7;28,17,12;22,20,21;23,21,24;29,24,24;17,10,6;23,10,4;13,3,1;12,4,1;16,7,4;23,21,23;27,22,30;25,20,25;17,6,2;18,7,2;14,4,1;7,2,1;15,10,13;26,22,29"]
    , ["RAID_SHARD", "gold", "25,24,24;25,24,24;26,25,25;25,24,24;25,24,24;25,24,24;25,24,24;26,24,24;24,23,23;24,23,23;24,23,23;28,27,26;26,25,25;24,23,23;24,23,23;24,23,23;23,22,22;23,22,22;48,44,39;89,73,58;80,63,52;58,50,45;30,28,28;23,22,22;22,21,21;37,35,32;115,95,70;70,55,48;64,50,46;78,64,59;58,52,49;21,20,20;25,23,20;26,24,22;91,72,55;101,92,93;79,71,74;85,75,81;62,56,53;25,23,20;30,26,20;32,28,22;80,68,58;66,56,56;68,57,57;72,60,57;44,39,34;30,27,20"]
    , ["RAID_KEY", "purple", "24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;23,23,23;23,23,23;24,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;29,24,20;89,45,12;28,24,21;22,22,22;22,22,22;22,22,22;22,22,22;21,20,20;23,21,20;55,32,16;71,40,14;23,21,20;22,20,21;21,20,20;22,21,21;23,21,24;23,22,25;23,21,24;43,28,21;68,37,17;25,22,24;23,21,24;23,21,24;27,23,30;27,23,30;26,22,30;26,22,30;57,22,20;66,30,24;40,18,22;26,22,30"]
    , ["RAID_BLOSSOM", "rainbow", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;23,22,22;36,31,31;32,29,29;39,30,30;23,22,22;22,22,22;21,21,21;22,21,21;33,24,24;52,29,31;69,16,19;79,24,29;52,33,35;23,21,21;22,21,22;22,21,22;26,24,24;35,21,22;50,11,12;81,18,21;35,30,30;22,21,22;27,23,27;27,23,27;33,27,31;43,27,29;40,16,17;50,31,33;38,29,32;27,23,27"]
    , ["RAID_NECKLACE", "red", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,21,22;23,20,22;22,21,22;22,22,22;22,21,22;24,21,22;23,22,22;21,21,21;21,21,21;22,20,21;21,20,20;22,20,21;22,20,21;22,20,21;21,21,21;22,20,20;22,20,20;22,20,20;23,19,19;34,27,26;23,19,20;22,20,20;22,20,20;28,17,17;28,17,17;28,17,17;28,17,17;61,48,51;28,18,18;28,17,17;28,17,17"]
    , ["RAID_NECKLACE", "red", "24,24,24;23,23,23;24,24,24;23,23,23;24,24,24;23,23,23;24,24,24;24,24,24;23,23,23;23,22,22;23,23,23;23,22,22;23,23,23;23,22,22;23,22,23;23,22,22;22,22,22;22,20,20;22,19,20;21,20,20;22,21,21;22,20,20;22,20,20;22,21,21;22,20,20;22,20,20;22,19,19;22,18,19;25,22,22;22,19,19;22,20,20;22,19,19;26,18,18;26,18,18;26,18,18;28,19,19;46,35,36;26,18,18;26,18,18;26,17,17;32,16,16;32,16,16;33,17,17;71,58,60;138,130,141;34,19,21;33,16,16;32,16,16"]   ; (as seen on the results screen)
    , ["RAID_SCARS", "red", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;21,21,21;21,21,21;28,17,16;26,20,18;21,21,21;26,19,18;27,17,16;21,21,21;22,20,20;22,20,20;26,18,17;25,18,17;22,20,20;26,18,17;25,18,17;22,20,20;28,17,17;28,17,17;28,17,17;28,17,17;28,17,17;28,17,17;28,17,17;28,17,17"]
    , ["RAID_SERUM", "red", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;24,23,23;25,23,22;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;23,20,20;28,20,17;23,21,21;22,22,22;22,22,22;22,22,22;22,22,22;21,21,21;21,21,21;25,19,18;44,18,11;21,21,21;21,21,21;21,21,21;21,21,21;22,20,20;22,20,20;24,17,17;38,12,8;33,16,14;22,20,20;22,20,20;22,20,20;28,17,17;28,17,17;28,17,17;28,17,17;80,10,8;49,18,15;28,17,17;28,17,17"]
    , ["PERK_MYTHICAL", "red", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;23,22,23;52,38,42;22,22,22;22,22,22;22,22,22;21,21,21;21,21,21;45,32,38;87,42,50;129,45,51;97,38,45;36,30,35;21,21,21;23,19,19;23,19,19;70,36,37;116,17,23;127,27,23;110,12,15;80,41,49;27,21,22;28,17,17;28,17,17;54,33,26;141,33,27;148,46,38;132,24,21;61,37,31;28,17,17"]
    , ["RAID_VESSEL", "red", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;27,23,22;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;28,22,22;102,24,19;64,35,28;23,22,22;22,22,22;22,22,22;21,21,21;21,21,21;28,22,22;99,34,32;90,31,24;62,29,24;50,24,20;23,20,20;23,19,19;23,19,19;38,22,20;110,40,33;107,35,30;127,61,43;79,26,21;23,19,19;28,17,17;28,17,17;28,17,17;77,49,41;124,43,37;129,44,33;70,32,28;28,17,17"]
    , ["RAID_V_VOID", "red", "23,25,25;24,24,24;24,24,24;24,23,24;24,24,24;25,24,25;25,24,24;25,24,23;23,22,23;23,23,24;22,23,23;22,23,25;22,22,24;23,23,23;23,23,23;23,23,22;22,22,21;21,21,24;19,19,30;10,9,22;17,13,33;21,20,23;23,22,23;22,23,20;22,20,20;21,20,22;15,11,43;23,13,53;94,69,135;25,13,61;22,21,25;21,20,20;25,19,19;26,19,20;20,13,38;27,17,68;38,23,70;24,15,61;27,21,52;23,18,22;29,17,17;31,17,17;28,17,31;21,12,59;39,31,71;24,15,38;28,15,26;30,16,16"]
    , ["RAID_V_BRUTE", "red", "25,24,24;25,24,24;25,24,24;25,25,25;25,25,25;25,24,24;25,24,24;25,24,24;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,23,23;24,24,24;24,23,23;23,22,22;23,22,22;42,32,22;98,71,38;66,45,28;52,49,46;38,38,38;22,22,22;22,21,21;24,22,20;73,44,19;119,93,62;148,122,91;149,136,120;35,33,31;21,20,20;25,19,19;26,19,18;59,31,15;50,25,15;144,93,73;135,94,63;39,27,21;25,19,19;30,17,17;31,17,16;48,20,10;83,46,36;159,62,58;99,59,36;41,24,20;30,17,17"]
    , ["RAID_V_PUGILIST", "red", "24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;25,25,25;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,22,22;23,22,22;22,24,25;26,47,49;22,26,27;26,33,33;19,45,46;23,22,22;21,20,20;21,24,25;30,53,56;21,30,31;43,90,94;70,132,134;22,55,56;22,21,21;24,18,18;24,21,22;22,37,40;27,51,55;81,110,113;85,141,144;31,52,53;25,19,19;30,16,16;31,19,20;33,38,41;61,74,79;65,92,99;50,85,88;47,83,86;30,25,25"]
    , ["RAID_V_NOXIOUS", "red", "24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;25,25,25;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,22,22;22,21,21;20,10,10;25,15,15;32,20,20;22,22,22;22,22,22;23,22,22;22,21,21;21,20,20;23,12,11;50,14,13;120,44,38;71,45,43;20,19,19;21,20,20;25,19,19;24,19,19;23,17,17;34,3,3;61,13,12;66,24,22;33,14,14;24,18,18;30,16,16;30,17,17;30,17,17;23,13,13;40,26,26;36,20,19;33,18,18;30,16,16"]
    , ["RAID_V_THUNDER", "red", "24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;25,25,25;24,24,24;23,23,23;23,23,23;25,24,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,22,22;23,22,21;36,34,22;30,29,25;23,23,22;24,24,22;22,22,22;23,22,22;21,20,20;22,21,20;33,31,20;68,65,41;126,124,89;66,64,47;36,35,34;22,21,21;24,18,18;25,19,19;50,45,31;41,36,22;99,93,60;80,77,66;39,35,30;25,19,19;30,16,16;30,17,17;34,22,19;29,22,14;67,61,44;70,63,51;34,22,20;30,17,17"]
    , ["PERK_LEGENDARY", "gold", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;50,48,47;80,76,62;44,43,41;22,22,22;22,22,22;21,21,21;21,21,21;58,53,43;101,93,74;137,127,69;120,113,95;64,55,42;21,21,21;22,21,20;25,24,22;94,92,90;134,105,55;168,144,54;151,119,50;96,92,89;27,26,24;28,25,20;28,25,20;91,74,50;156,107,25;170,127,35;163,115,22;101,78,46;28,26,20"]
    , ["RAID_LIGHTNING", "purple", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;23,22,22;24,22,23;24,22,23;24,22,23;26,23,27;26,23,27;23,22,23;21,21,21;21,21,21;21,21,21;24,23,32;23,23,30;30,28,43;45,43,67;24,21,24;21,20,22;21,20,22;22,20,22;24,21,27;43,47,74;31,30,52;34,33,52;22,20,22;25,22,28;25,22,28;25,22,28;26,22,28;30,28,45;30,27,45;26,23,29;25,22,28"]
    , ["PERK_EPIC", "purple", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;22,22,22;35,31,40;22,22,22;22,22,22;22,22,22;21,21,21;21,21,21;21,21,21;43,42,43;76,55,104;44,43,45;21,21,21;21,21,21;22,20,22;23,22,24;50,40,58;88,70,106;76,38,130;77,51,105;52,40,60;25,23,26;25,22,28;25,22,28;36,21,67;66,37,114;70,37,113;58,23,110;50,33,82;25,22,28"]
    , ["RAID_VEIL", "blue", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;22,22,22;23,23,28;37,23,18;22,22,22;22,22,22;21,21,21;21,21,21;21,21,21;48,25,19;48,30,59;28,22,25;22,23,25;21,21,21;21,21,23;21,21,23;26,19,21;38,19,18;80,57,69;88,48,50;24,21,23;21,21,23;21,23,27;21,23,27;52,39,40;84,32,25;71,47,57;45,29,40;23,24,31;21,23,27"]
    , ["RAID_COUNTER", "red", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,22,22;23,22,22;35,31,23;27,26,22;24,23,22;23,22,22;22,22,22;23,22,22;21,20,20;27,25,20;99,82,42;108,92,51;118,108,84;67,58,35;51,46,38;23,22,21;24,18,18;27,21,19;89,71,34;150,128,86;162,150,126;149,136,108;58,50,43;25,19,19;30,16,16;30,17,17;83,60,23;153,131,85;160,140,99;126,106,70;75,57,32;31,18,17"]
    , ["FRAGMENT", "rainbow", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,21,21;22,21,21;26,25,24;31,30,26;22,22,21;22,22,21;22,21,21;22,22,22;22,21,21;22,21,22;94,86,72;112,104,60;101,86,30;62,52,28;22,21,20;22,21,21;25,23,25;26,23,26;48,43,35;148,126,43;150,123,49;121,87,32;48,43,30;25,23,25;30,24,31;30,25,32;38,32,31;118,85,29;138,106,34;92,78,44;62,53,43;30,25,32"]]
; Colossal Titan raid (ABERRANT) rewards, same layout as RAID_SIGS. Made 2026-12-02 from the first
; Colossal results (debug\rewards) and the raid's DROPS list (each box shrunk to 74 px - those read
; 0.5-2.4 from the real result icons). Keys, Mythic Vessels and the named vessels come from RAID_SIGS.
COLOSSAL_SIGS := [
      ["COL_MASK", "purple", "24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;24,24,24;23,23,23;23,23,23;23,23,23;24,24,24;23,23,23;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;21,21,21;21,20,20;25,19,15;25,14,9;16,9,7;15,10,8;18,16,15;20,20,20;23,22,25;24,20,20;39,14,9;37,11,8;21,5,5;4,0,0;3,3,3;22,20,23;27,23,30;26,20,25;42,16,11;33,12,8;24,11,8;5,1,1;6,4,4;25,22,28"]   ; result game
    , ["COL_MASK", "purple", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;24,24,24;23,23,23;23,23,23;23,23,23;24,24,24;23,23,23;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;21,21,21;20,20,20;24,19,16;25,14,10;16,10,7;15,10,8;18,16,14;20,20,20;23,21,24;22,20,23;38,16,11;38,12,8;21,5,5;4,1,1;3,2,3;21,20,22;27,23,30;27,22,29;42,17,14;35,12,9;24,10,8;5,1,1;6,3,4;25,21,27"]   ; result game
    , ["COL_SWEATER", "gold", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;24,24,24;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;20,20,20;24,22,21;40,31,24;51,39,30;72,63,52;45,35,27;37,30,23;22,21,20;24,23,20;27,22,17;24,8,2;35,13,5;51,31,20;30,13,5;22,7,3;23,21,18;30,27,20;27,22,16;21,6,2;43,21,10;40,20,9;30,12,4;22,6,2;27,24,18"]   ; result game
    , ["COL_SHARD", "gold", "24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;24,24,24;26,26,26;24,24,24;23,23,23;24,24,24;23,23,23;22,22,22;22,22,22;36,36,36;112,110,106;113,104,97;58,50,48;27,27,27;22,22,22;21,21,21;30,30,29;121,115,106;151,140,130;147,118,107;115,88,84;65,65,62;20,20,20;25,23,20;25,24,21;104,96,89;142,121,110;99,70,66;117,104,98;87,80,73;24,22,20;30,27,20;29,26,20;72,64,57;96,71,65;94,82,82;83,83,89;56,52,48;29,26,20"]   ; result unknown 20261202223525
    , ["COL_BOMB", "gold", "24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;24,24,24;60,46,27;67,47,25;55,41,25;24,24,24;23,23,23;22,22,22;22,22,22;24,23,22;92,54,16;108,61,15;70,40,11;22,22,22;22,22,22;21,21,21;20,20,20;20,20,20;48,28,15;116,77,37;18,13,10;20,20,20;20,20,20;25,23,20;25,24,21;62,55,41;74,55,20;139,93,20;51,33,15;60,52,35;24,22,20;30,27,20;30,27,20;89,77,50;123,94,48;137,101,51;106,83,53;60,51,35;29,26,20"]   ; result unknown 20261202224952
    , ["COL_MUSHROOM", "blue", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;37,37,37;72,72,71;33,33,33;23,23,23;24,23,23;22,22,22;22,22,22;25,25,24;130,130,123;174,174,165;102,102,98;22,22,22;23,22,22;21,20,20;21,21,21;25,25,24;141,141,113;175,175,149;116,116,102;21,21,21;21,20,20;21,21,24;21,22,25;21,22,24;58,59,47;125,125,103;45,46,42;22,22,25;22,22,24;22,24,30;22,24,30;22,24,30;30,32,37;94,95,89;23,25,31;23,24,30;23,24,30"]   ; result unknown 20261202223525
    , ["COL_ATTIRE", "purple", "24,24,24;24,24,24;25,25,25;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;24,24,24;48,45,41;36,35,32;34,34,32;24,24,23;24,24,24;23,23,23;22,22,22;25,24,24;111,97,82;136,122,103;140,124,104;104,92,78;63,57,50;22,22,22;21,21,21;21,21,21;65,60,53;114,104,90;142,123,101;128,110,92;77,69,59;20,20,20;23,22,25;23,21,24;23,21,24;36,29,26;44,36,28;39,32,26;23,21,24;22,21,24;27,23,30;26,23,30;27,24,30;30,18,16;37,11,0;28,11,5;26,23,29;26,23,30"]   ; result unknown 20261202233351
    , ["COL_ATTIRE", "purple", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;24,24,24;48,45,41;36,35,32;34,34,32;24,24,23;23,23,23;23,23,23;22,22,22;27,26,25;111,97,83;137,123,103;140,124,103;104,92,78;62,56,50;22,22,22;20,20,20;21,21,21;65,60,53;116,107,92;142,123,101;129,112,92;76,68,58;21,21,21;23,21,24;23,21,24;23,21,24;39,32,27;44,35,27;40,33,27;23,21,24;22,21,24;27,23,30;26,23,29;27,23,30;33,19,16;35,10,0;27,11,4;27,23,30;26,23,30"]   ; result unknown 20261202233526
    , ["COL_SCARS", "red", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;20,20,20;20,20,21;22,21,20;20,20,20;20,21,21;20,20,20;22,21,20;20,20,20;24,19,19;25,19,19;52,30,26;34,24,22;24,19,19;34,24,22;46,28,24;24,19,19;29,17,17;29,17,17;65,38,32;77,46,39;29,17,17;79,48,40;49,28,24;29,17,17"]   ; DROPS list
    , ["COL_SERUM", "red", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;24,24,23;32,29,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;26,19,18;23,15,10;23,22,22;22,22,22;22,22,22;22,22,22;22,22,22;20,20,20;20,20,20;26,18,16;51,16,4;31,26,20;20,20,20;20,20,20;20,20,20;24,19,19;24,19,19;29,18,17;71,12,4;130,18,7;32,18,17;24,19,19;24,19,19;29,17,17;29,17,17;29,17,17;44,13,13;98,3,2;39,10,8;29,17,17;29,17,17"]   ; DROPS list
    , ["PERK_MYTHICAL", "red", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;24,23,23;61,42,46;22,22,22;23,22,22;22,22,22;20,20,20;21,20,20;62,45,54;110,41,46;137,41,42;106,37,44;27,25,28;20,20,20;24,19,19;26,20,20;85,30,30;119,13,17;131,36,31;118,16,17;68,34,38;24,18,19;29,17,17;36,20,21;83,37,32;152,46,37;144,43,37;122,23,20;56,29,26;29,17,17"]   ; DROPS list
    , ["COL_CLOAK", "red", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;25,24,23;26,25,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;37,27,17;34,19,5;31,25,19;16,10,8;27,20,18;22,22,22;20,20,20;20,20,20;18,17,17;13,11,11;6,3,1;27,14,7;20,20,20;20,20,20;24,19,19;24,19,19;22,16,15;44,31,22;121,96,84;76,43,18;24,19,18;24,19,19;29,17,17;29,17,17;26,13,13;37,30,23;69,52,39;43,12,4;32,16,15;29,17,17"]   ; DROPS list
    , ["COL_BOMB", "gold", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;57,43,27;64,46,26;56,41,25;23,23,23;23,23,23;22,22,22;22,22,22;20,21,22;96,56,18;106,59,13;78,41,8;20,21,22;22,22,22;20,20,20;20,21,20;21,21,20;44,22,11;122,82,41;14,10,8;21,21,20;21,21,21;24,22,20;24,23,20;64,58,44;74,54,19;143,96,22;52,32,13;66,58,39;24,22,20;29,27,20;29,27,20;92,78,49;126,99,54;142,107,55;101,78,49;71,60,41;29,26,20"]   ; DROPS list
    , ["COL_SHARD", "gold", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;33,33,32;118,117,113;117,108,100;57,49,46;24,24,24;22,22,22;20,21,20;28,28,27;124,118,108;153,143,134;148,121,109;120,92,87;62,63,60;20,21,20;24,22,20;24,22,20;107,100,93;145,124,112;99,67,63;118,106,101;85,79,72;24,22,20;29,26,20;29,27,20;70,62,55;97,71,65;93,82,82;86,86,91;59,53,49;29,27,20"]   ; DROPS list
    , ["PERK_LEGENDARY", "gold", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;23,23,23;70,68,67;97,92,75;52,51,50;23,23,23;22,22,22;20,21,20;21,21,21;95,85,68;123,111,80;146,132,59;146,130,96;68,62,53;21,21,21;24,22,20;34,32,28;90,87,82;145,112,40;170,145,55;147,117,42;76,74,72;24,23,20;29,27,20;30,27,20;93,71,41;146,92,20;170,109,23;144,94,24;82,62,37;29,26,20"]   ; DROPS list
    , ["COL_SWEATER", "gold", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;20,20,20;27,25,23;45,36,29;54,43,33;71,62,51;47,37,29;39,33,27;20,21,21;24,22,20;28,21,16;17,4,1;37,14,4;53,33,23;26,11,4;18,6,3;24,23,20;29,27,20;26,21,15;22,6,2;50,26,12;42,20,9;29,11,4;20,6,2;30,27,20"]   ; DROPS list
    , ["COL_ATTIRE", "purple", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;25,25,25;62,58,53;32,32,31;31,31,29;22,22,23;23,23,23;23,23,23;22,22,22;26,26,25;128,111,93;147,132,111;149,133,111;114,101,85;70,65,56;21,21,22;20,20,20;21,21,21;75,69,60;119,109,94;142,122,101;130,112,93;86,77,66;20,20,20;22,21,24;22,21,24;22,21,24;40,32,28;49,40,31;44,38,31;22,21,24;22,21,24;27,23,30;27,23,30;27,23,30;37,20,16;47,16,1;34,13,3;26,22,29;26,23,30"]   ; DROPS list
    , ["COL_MASK", "purple", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;22,22,22;21,20,21;20,20,21;25,20,15;25,15,10;15,9,8;16,11,9;18,17,15;21,20,20;23,21,24;26,21,20;40,14,8;38,11,7;22,6,5;4,0,0;2,2,1;22,21,24;26,23,30;28,20,24;39,14,12;32,10,7;20,7,5;4,1,0;3,1,1;25,22,29"]   ; DROPS list
    , ["COL_MUSHROOM", "blue", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;49,49,48;88,88,87;39,39,38;23,23,23;23,23,23;22,22,22;22,22,22;26,26,25;156,156,148;175,175,168;110,110,107;22,22,22;22,22,22;20,20,21;20,20,21;22,22,22;156,156,122;175,175,149;117,117,103;20,20,21;20,20,21;21,22,24;21,22,24;21,22,24;53,54,45;123,124,103;40,41,37;21,22,24;21,22,24;22,24,30;22,24,30;22,24,30;30,32,37;99,100,94;22,24,30;22,24,30;22,24,30"]   ; DROPS list
    , ["COL_EXPLOSION", "blue", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;23,23,23;22,22,22;22,22,22;28,25,22;50,33,19;55,39,21;58,36,17;33,24,20;22,22,22;20,20,21;20,20,21;35,35,35;85,64,42;57,41,26;106,64,21;70,39,13;20,20,21;21,22,24;21,22,24;48,44,38;66,56,43;88,55,24;88,61,30;64,44,26;21,22,24;22,24,30;22,24,30;51,39,30;58,54,51;43,43,47;60,51,40;69,46,22;22,24,30"]   ; DROPS list
    , ["COL_RAREPERK", "blue", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;23,23,23;23,23,23;23,23,23;23,24,25;23,23,23;23,23,23;24,24,24;22,22,22;22,22,22;22,22,22;22,23,23;35,56,67;22,22,22;22,22,22;22,22,22;21,21,21;20,20,20;21,21,21;56,59,60;67,104,121;61,64,67;20,21,21;20,20,20;21,22,25;22,22,25;38,48,58;56,84,104;41,86,110;50,80,104;28,52,63;21,22,25;22,24,29;22,25,31;44,51,58;89,113,120;54,103,121;82,107,114;34,49,57;22,24,30"]   ; result game-02
    , ["COL_RAREPERK", "blue", "24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;24,24,24;23,23,23;24,24,24;23,23,23;23,23,23;23,23,24;24,24,24;23,23,23;23,23,23;22,22,22;22,22,22;22,22,22;24,25,25;36,57,66;22,22,22;22,22,22;22,22,22;20,20,20;20,20,20;23,23,23;63,68,70;66,101,119;58,62,64;20,20,20;21,21,21;21,21,24;22,24,26;42,56,66;57,87,109;39,84,109;50,80,104;28,51,62;21,22,25;22,24,30;23,25,31;54,62,69;91,118,126;53,101,120;81,106,113;33,49,56;22,24,30"]]   ; result game-03
; Digit stencils for the reward numbers, learned from your overnight results (1920x1080).
; Each is 17 rows x its width, values 0 (background) .. 1 (text), row by row.
DIGIT_W := Map("0", 10, "1", 6, "2", 7, "3", 8, "4", 7, "5", 7, "6", 9, "7", 7, "8", 8, "9", 8, ",", 5)
DIGIT_T := Map(
    "0", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.01,0.01,0.07,0.14,0.17,0.16,0.15,0.1,0.03,0,0.04,0.09,0.28,0.39,0.38,0.36,0.39,0.36,0.17,0.02,0.05,0.22,0.36,0.26,0.1,0.05,0.17,0.34,0.28,0.08,0.1,0.33,0.43,0.17,0.03,0.01,0.08,0.33,0.38,0.17,0.13,0.36,0.42,0.16,0.02,0.01,0.06,0.32,0.39,0.2,0.15,0.38,0.42,0.15,0.02,0.01,0.06,0.31,0.4,0.2,0.19,0.39,0.43,0.18,0.03,0.01,0.08,0.34,0.38,0.17,0.15,0.3,0.4,0.25,0.07,0.02,0.15,0.35,0.3,0.09,0.06,0.12,0.32,0.42,0.38,0.35,0.39,0.38,0.18,0.03,0.02,0.03,0.12,0.21,0.23,0.21,0.22,0.16,0.06,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0",
    "1", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.01,0.03,0.11,0.06,0,0.01,0.07,0.27,0.44,0.31,0.1,0.01,0.05,0.23,0.46,0.29,0.04,0,0.04,0.2,0.47,0.28,0.03,0,0.04,0.21,0.47,0.28,0.03,0,0.04,0.21,0.47,0.28,0.03,0.01,0.04,0.21,0.47,0.28,0.03,0.01,0.05,0.23,0.5,0.31,0.04,0.01,0.07,0.29,0.56,0.37,0.07,0,0.02,0.12,0.28,0.17,0.01,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0",
    "2", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.1,0.16,0.17,0.18,0.16,0.07,0.01,0.29,0.35,0.36,0.42,0.44,0.26,0.07,0.02,0.03,0.06,0.23,0.36,0.27,0.1,0.01,0,0.03,0.15,0.3,0.26,0.11,0.01,0.02,0.08,0.2,0.29,0.17,0.04,0,0.04,0.14,0.23,0.22,0.09,0.01,0.04,0.12,0.22,0.18,0.07,0.01,0,0.16,0.27,0.31,0.2,0.06,0.01,0,0.41,0.47,0.4,0.32,0.25,0.17,0.12,0.24,0.25,0.18,0.13,0.11,0.08,0.06,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0",
    "3", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.04,0.11,0.18,0.19,0.2,0.14,0.04,0,0.17,0.32,0.39,0.41,0.47,0.41,0.2,0.05,0.08,0.05,0.06,0.15,0.32,0.36,0.19,0.03,0.07,0.01,0,0.07,0.26,0.32,0.17,0.02,0.06,0.05,0.17,0.37,0.46,0.32,0.1,0.01,0.05,0.07,0.23,0.45,0.52,0.36,0.13,0.01,0.03,0.01,0.03,0.14,0.36,0.47,0.31,0.11,0.01,0,0,0.06,0.29,0.49,0.39,0.15,0,0,0,0.05,0.28,0.46,0.35,0.13,0,0.03,0.08,0.16,0.26,0.29,0.17,0.04,0.12,0.37,0.52,0.46,0.28,0.09,0.01,0,0.04,0.18,0.27,0.21,0.09,0.01,0,0,0,0,0,0,0,0,0,0",
    "4", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.01,0.06,0.13,0.12,0.05,0,0.01,0.05,0.23,0.41,0.37,0.17,0.01,0.03,0.14,0.37,0.53,0.42,0.18,0.02,0.06,0.22,0.46,0.58,0.45,0.19,0.04,0.1,0.2,0.34,0.48,0.4,0.17,0.13,0.21,0.23,0.32,0.46,0.42,0.2,0.3,0.38,0.36,0.45,0.61,0.57,0.33,0.23,0.28,0.28,0.41,0.61,0.6,0.35,0.01,0.01,0.06,0.24,0.48,0.51,0.28,0,0,0.03,0.15,0.35,0.37,0.17,0,0,0.02,0.09,0.21,0.22,0.08,0,0,0,0.01,0.04,0.04,0.01,0,0,0,0,0,0,0",
    "5", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.15,0.22,0.21,0.2,0.16,0.09,0,0.42,0.49,0.44,0.39,0.31,0.19,0.03,0.39,0.46,0.35,0.26,0.15,0.03,0.01,0.32,0.41,0.31,0.22,0.1,0.02,0.01,0.18,0.32,0.37,0.4,0.34,0.23,0.05,0.09,0.18,0.28,0.38,0.43,0.38,0.13,0.02,0,0.02,0.09,0.27,0.35,0.19,0.01,0,0.01,0.08,0.24,0.35,0.2,0.01,0.01,0.03,0.09,0.27,0.39,0.18,0.02,0.04,0.08,0.15,0.23,0.24,0.06,0.13,0.27,0.34,0.36,0.18,0.05,0.01,0.07,0.13,0.14,0.15,0.04,0,0,0,0,0,0,0,0,0",
    "6", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.02,0.02,0.01,0.01,0,0,0,0.02,0.16,0.24,0.24,0.11,0.04,0.01,0.04,0.01,0.11,0.22,0.15,0.06,0.02,0,0,0.11,0.11,0.24,0.31,0.14,0.03,0,0,0,0.17,0.26,0.3,0.33,0.26,0.12,0.03,0.02,0.01,0.24,0.38,0.35,0.32,0.34,0.28,0.23,0.13,0.06,0.22,0.4,0.33,0.22,0.17,0.17,0.34,0.36,0.13,0.19,0.41,0.31,0.17,0.12,0.08,0.39,0.49,0.23,0.18,0.38,0.3,0.17,0.12,0.04,0.33,0.47,0.27,0.12,0.28,0.29,0.25,0.15,0.08,0.31,0.41,0.23,0.04,0.12,0.3,0.45,0.41,0.34,0.38,0.31,0.12,0.01,0.01,0.13,0.25,0.24,0.19,0.17,0.1,0.04,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0",
    "7", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.06,0.11,0.12,0.14,0.15,0.13,0.07,0.3,0.4,0.43,0.46,0.5,0.47,0.33,0.07,0.09,0.08,0.15,0.31,0.35,0.25,0.01,0.01,0,0.03,0.2,0.27,0.16,0.01,0.01,0.02,0.07,0.24,0.21,0.07,0.01,0.01,0.03,0.12,0.25,0.16,0.03,0.02,0.01,0.1,0.21,0.21,0.11,0.01,0.03,0.03,0.17,0.25,0.15,0.08,0.01,0.04,0.09,0.28,0.29,0.09,0.03,0.01,0.05,0.19,0.31,0.25,0.05,0.01,0.01,0.15,0.31,0.31,0.18,0.03,0,0,0.06,0.15,0.1,0.07,0.01,0,0,0,0,0,0,0,0,0",
    "8", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.02,0.04,0.07,0.05,0.03,0,0.01,0.07,0.2,0.36,0.46,0.4,0.26,0.1,0.04,0.14,0.27,0.33,0.3,0.32,0.32,0.2,0.1,0.21,0.36,0.32,0.19,0.25,0.37,0.31,0.06,0.17,0.34,0.4,0.34,0.33,0.32,0.2,0.03,0.14,0.31,0.45,0.46,0.39,0.29,0.14,0.03,0.11,0.26,0.4,0.45,0.42,0.34,0.17,0.05,0.12,0.24,0.33,0.35,0.38,0.35,0.21,0.16,0.22,0.29,0.22,0.12,0.22,0.35,0.31,0.19,0.27,0.35,0.26,0.14,0.23,0.36,0.32,0.14,0.25,0.43,0.46,0.4,0.4,0.41,0.26,0.05,0.1,0.21,0.26,0.23,0.21,0.2,0.1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0",
    "9", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.02,0.02,0.09,0.15,0.18,0.18,0.13,0.06,0.1,0.17,0.31,0.38,0.4,0.43,0.41,0.26,0.17,0.28,0.28,0.19,0.12,0.21,0.37,0.31,0.25,0.35,0.3,0.12,0.04,0.12,0.36,0.35,0.25,0.37,0.35,0.18,0.05,0.13,0.37,0.37,0.2,0.31,0.36,0.25,0.11,0.18,0.41,0.39,0.12,0.14,0.29,0.36,0.33,0.38,0.5,0.42,0.07,0.04,0.13,0.25,0.31,0.4,0.48,0.38,0.04,0.01,0,0.03,0.1,0.25,0.36,0.28,0.02,0,0,0.03,0.11,0.19,0.2,0.12,0.01,0.01,0.07,0.2,0.29,0.21,0.06,0.01,0,0,0.03,0.07,0.11,0.05,0.01,0,0,0,0,0,0,0,0,0",
    ",", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0.01,0,0,0,0.02,0.04,0.01,0,0.01,0.05,0.05,0.01,0,0.01,0.04,0.07,0.01,0,0,0.04,0.08,0.01,0,0,0.03,0.09,0.02,0,0,0.04,0.1,0.03,0,0.01,0.06,0.12,0.07,0.05,0.02,0.05,0.22,0.33,0.38,0.24,0.06,0.16,0.32,0.39,0.25,0.06,0.06,0.15,0.22,0.14,0.05,0.02,0.05,0.08,0.04,0.02,0,0.01,0.02,0,0")

; ---------------------------- DETECTION -------------------------------------
; Points tuned on 1920x1080 frames from your recording.
PTS_HUD    := Grid([740, 820, 1100, 1180], Range(960, 1000, 5))  ; ability slot borders
PTS_LEAVE  := Grid(Range(680, 825, 15), [832, 846, 858])         ; LEAVE button
PTS_MOD    := Grid(Range(885, 1035, 15), [832, 846, 858])        ; MODIFIERS button
PTS_RETRY  := Grid(Range(1090, 1240, 15), [832, 846, 858])       ; RETRY button
PTS_BORDER := Grid([574, 576], Range(300, 800, 25))              ; results panel left border
PTS_TITLE  := Grid(Range(695, 760, 5), Range(225, 260, 5))       ; "MI" of "MISSION COMPLETED"
; spread over the whole screen + the Roblox button in the top-left corner (drawn on every game screen)
PTS_BLANK  := Grid(Range(40, 1880, 230), Range(30, 1050, 170))
PTS_RBXBTN := Grid(Range(34, 62, 4), Range(28, 56, 4))

IsGold(r, g, b) => r > 140 && g > 100 && b < 130 && r - b > 70
IsButton(r, g, b) => r > 200 && g > 150 && r - b > 50

Detect(grab := true) {
    global RES_DY
    static blankAt := 0, slowLogAt := 0
    if grab {
        t0 := A_TickCount
        Cap.Grab()
        if (A_TickCount - t0 > 400 && A_TickCount - slowLogAt > 60000) {
            slowLogAt := A_TickCount
            LogLine("slow: taking a screen picture took " (A_TickCount - t0) " ms (PC busy, or a slow remote desktop)")
        }
    }
    s := {}
    ; Windows sometimes hands back an all-black picture (seen once at 7:51 on 20 Nov, for 40+ s, while
    ; the game showed fine). That's no picture at all - the raid code mustn't take it for a cutscene.
    s.blind := BlankGrab()
    if (s.blind && !blankAt) {
        blankAt := A_TickCount
        LogLine("screen picture came back all black (Windows gave no picture) - not acting on it")
        RaidShot("black-picture")
    } else if (!s.blind && blankAt) {
        LogLine(Format("screen picture is back after {:.1f} s", (A_TickCount - blankAt) / 1000))
        blankAt := 0
    }
    s.hud    := HudFrac()
    ; the results panel at its normal height, then 27 px higher (a HEAL button under it pushes
    ; the whole panel up). Not looked for while the ability bar shows.
    for dy in RES_SHIFTS {
        s.dy     := dy
        s.leave  := Frac(PTS_LEAVE, IsButton, dy)
        s.mod    := Frac(PTS_MOD, IsButton, dy)
        s.retry  := Frac(PTS_RETRY, IsButton, dy)
        s.border := BorderFrac(dy)
        s.title  := Frac(PTS_TITLE, IsGold, dy)
        ; LEAVE + MODIFIERS buttons AND the panel's gold left edge, with the dark gaps between the
        ; buttons and no ability bar showing. (The buttons alone aren't enough: a gold bar in the
        ; fight HUD sits at the same height and once made a fight look like a results screen.)
        s.results := s.leave >= 0.6 && s.mod >= 0.6 && s.border >= 0.6 && s.hud < 0.5 && ButtonGapsDark(dy)
        if (s.results || s.hud >= 0.5)
            break
    }
    if !s.results
        s.dy := 0, s.leave := Frac(PTS_LEAVE, IsButton), s.mod := Frac(PTS_MOD, IsButton), s.retry := Frac(PTS_RETRY, IsButton)
            , s.border := BorderFrac(), s.title := Frac(PTS_TITLE, IsGold)
    else
        RES_DY := s.dy
    s.win := s.results && s.title >= 0.08
    s.state := s.results ? "results" : (s.hud >= 0.5 ? "mission" : "other")
    ScreenChangeLog(s)
    return s
}

; While farming: one log line when what's on screen changes (fight <-> other <-> results), once the
; new screen has held for 0.4 s - quick flickers aren't logged, only counted.
ScreenChangeLog(s) {
    static logged := "", cand := "", candAt := 0, flick := 0
    static names := Map("mission", "fight (ability bar)", "results", "results", "other", "other screen")
    if (!IsSet(G) || !G.running) {        ; (test modes run before G exists)
        logged := cand := "", flick := 0
        return
    }
    if (s.state != cand) {
        if (cand != "" && cand != logged)
            flick++                       ; a screen that showed for under 0.4 s
        cand := s.state, candAt := A_TickCount
    }
    if (cand != logged && A_TickCount - candAt >= 400) {
        LogLine(Format("screen: {} -> {} · ability bar {:.2f} · results panel {:.2f}/{:.2f}/{:.2f}{}{}"
            , logged = "" ? "start" : names[logged], names[cand], s.hud, s.leave, s.mod, s.border
            , s.blind ? " · ALL BLACK picture" : "", flick ? " · " flick " quick flicker(s) before" : ""))
        logged := cand, flick := 0
    }
}

; The ability bar: its slot borders are 1-2 px gold lines, which blur away when a 720p / 768p screen is
; stretched to 1920x1080 (or the picture is soft). So each point counts as gold if any pixel within 3 px
; to its left or right is gold. (Test matrix 2026-11-26: 720p misses 5 -> see the log of that change.)
HudFrac() {
    n := 0
    for p in PTS_HUD {
        x := p[1] - 3
        while (x <= p[1] + 3) {
            c := Cap.Pixel(x, p[2])
            if IsGold((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) {
                n++
                break
            }
            x++
        }
    }
    return n / PTS_HUD.Length
}

; Is the last grab pure black everywhere, the Roblox button too? (A real black screen in the game still
; has the Roblox button in the corner.)
BlankGrab() {
    for p in PTS_BLANK
        if (Cap.Pixel(p[1], p[2]) & 0xFFFFFF)
            return false
    for p in PTS_RBXBTN
        if (Cap.Pixel(p[1], p[2]) & 0xFFFFFF)
            return false
    return true
}

; The thin dark gaps between LEAVE | MODIFIERS | RETRY on the results panel.
ButtonGapsDark(dy := 0) {
    for x in [856, 1063]
        for y in [840, 846, 852] {
            c := Cap.Pixel(x, y + dy)
            if (((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF) > 300)
                return false
        }
    return true
}

; Left edge of the results panel: for each height, is there gold anywhere between x 562 and 590?
BorderFrac(dy := 0) {
    n := 0, tot := 0
    y := 300
    while (y <= 800) {
        tot++
        x := 562
        while (x <= 590) {
            c := Cap.Pixel(x, y + dy)
            if IsGold((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) {
                n++
                break
            }
            x += 2
        }
        y += 25
    }
    return n / tot
}

Frac(pts, fn, dy := 0) {
    n := 0
    for p in pts {
        c := Cap.Pixel(p[1], p[2] + dy)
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

; Everything in this script is measured on a 1920x1080 screen. On other screen sizes
; (2560x1440, 1366x768, ...) the screen picture is resized to 1920x1080 before it's checked,
; and every mouse position is resized to the real screen with MoveTo().
REF_W := 1920, REF_H := 1080
SX(x) => Round(x * A_ScreenWidth / REF_W)
SY(y) => Round(y * A_ScreenHeight / REF_H)
MoveTo(x, y, speed := 2) => MouseMove(SX(x), SY(y), speed)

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
        this.w := REF_W         ; the picture is always 1920x1080, whatever the screen size
        this.h := REF_H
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
        if (A_ScreenWidth = this.w && A_ScreenHeight = this.h) {
            DllCall("BitBlt", "Ptr", this.hdc, "Int", 0, "Int", 0, "Int", this.w, "Int", this.h
                , "Ptr", sdc, "Int", 0, "Int", 0, "UInt", 0x00CC0020)
        } else {
            DllCall("SetStretchBltMode", "Ptr", this.hdc, "Int", 4)          ; HALFTONE = smooth resize
            DllCall("SetBrushOrgEx", "Ptr", this.hdc, "Int", 0, "Int", 0, "Ptr", 0)
            DllCall("StretchBlt", "Ptr", this.hdc, "Int", 0, "Int", 0, "Int", this.w, "Int", this.h
                , "Ptr", sdc, "Int", 0, "Int", 0, "Int", A_ScreenWidth, "Int", A_ScreenHeight, "UInt", 0x00CC0020)
        }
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

    ; Save part of the last grabbed screen as a PNG (for the text reader).
    static SaveCrop(path, x, y, w, h) {
        static token := 0
        if !token {
            DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
            si := Buffer(24, 0)
            NumPut("UInt", 1, si)
            DllCall("gdiplus\GdiplusStartup", "UPtr*", &token, "Ptr", si, "Ptr", 0)
        }
        pBmp := 0
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", this.w * 4
            , "Int", 0x22009, "Ptr", this.bits + (y * this.w + x) * 4, "Ptr*", &pBmp)
        clsid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsid)
        r := DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pBmp, "WStr", path, "Ptr", clsid, "Ptr", 0)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
        return r = 0
    }

    ; Save part of the screen for the text reader: light text turned dark on white and made 4x bigger
    ; (small light-on-dark numbers are hard for it to read as they are).
    static SaveCropForText(path, x, y, w, h, scale := 3, thr := 40) {
        static token := 0
        if !token {
            DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
            si := Buffer(24, 0)
            NumPut("UInt", 1, si)
            DllCall("gdiplus\GdiplusStartup", "UPtr*", &token, "Ptr", si, "Ptr", 0)
        }
        small := Buffer(w * h * 4)
        loop h {
            j := A_Index - 1
            loop w {
                c := this.Pixel(x + A_Index - 1, y + j)
                m := Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF)
                v := 255 - Min(255, Max(0, (m - thr) * 2))
                NumPut("UInt", 0xFF000000 | (v << 16) | (v << 8) | v, small, (j * w + A_Index - 1) * 4)
            }
        }
        pS := 0, pB := 0, gr := 0
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", w * 4, "Int", 0x26200A, "Ptr", small, "Ptr*", &pS)
        BW := w * scale + 120, BH := h * scale + 80
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", BW, "Int", BH, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &pB)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pB, "Ptr*", &gr)
        DllCall("gdiplus\GdipGraphicsClear", "Ptr", gr, "UInt", 0xFFFFFFFF)
        DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", gr, "Int", 7)    ; high quality bicubic
        DllCall("gdiplus\GdipDrawImageRectI", "Ptr", gr, "Ptr", pS, "Int", 60, "Int", 40, "Int", w * scale, "Int", h * scale)
        clsid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsid)
        r := DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pB, "WStr", path, "Ptr", clsid, "Ptr", 0)
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gr)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pB)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pS)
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
        if (d.state != "other")
            best := d.state               ; results / mission
    }
    if best = "" {
        ; the colour checks missed it (night sky, new banners ...) - read the words on screen instead
        best := TextScreen()
        if (best = "")
            best := RobloxAppScreen()
        if (best != "")
            scores[best " (text)"] := 1
        else
            best := "unknown"
    }
    return {name: best, scores: scores}
}

; Which lobby screen is it, by the words on it? Uses the last screen grab. "" = none of them.
;   lobby: big PLAY button + SWITCH LOBBY        mode:  MISSIONS / WAVES / RAIDS cards
;   map:   DIFFICULTY + MAPS                     party: PLAYERS + START button
;   mods:  MODIFIERS title + BACK button
TextScreen() {
    Has(box, word) => InStr(NameKey(ReadText(box[1], box[2], box[3], box[4], false)), word)
    try {
        mid := NameKey(ReadText(570, 410, 400, 70, false))          ; panel heading: PLAYERS or MODIFIERS
        if (InStr(mid, "MODIFIERS") && Has([860, 840, 220, 60], "BACK"))
            return "mods"
        if (InStr(mid, "PLAYERS") && Has([660, 840, 600, 60], "START"))
            return "party"
        if Has([640, 385, 320, 75], "DIFFICULTY") {
            right := NameKey(ReadText(1200, 280, 250, 60, false))     ; (clear of Duck's own box on 1366x768)
            if InStr(right, "MAPS")
                return "map"
            if InStr(right, "RAID")
                return "raidmap"                                     ; raid menu: RAID list on the right
        }
        cards := NameKey(ReadText(280, 330, 1000, 90, false))
        if (InStr(cards, "MISSIONS") && (InStr(cards, "WAVES") || InStr(cards, "RAIDS")))
            return "mode"
        if (Has([1460, 840, 430, 170], "PLAY") && Has([20, 826, 250, 50], "LOBBY"))
            return "lobby"
        if Has([1600, 980, 160, 55], "START")
            return "raidparty"                                       ; raid made: START under its picture
    }
    return ""
}

; ---- other players in your game ----------------------------------------------------------
; Another player in the game breaks the macro (Retry waits for their vote, they move the fight ...).
; In the lobby (FEMALE TITAN / OUTSKIRTS panel with "PLAYERS: 2 / 8") everyone but you has a KICK
; button next to their name: press each one, looking again after every press (the list moves up).
; Returns how many KICKs it pressed.
KickPlayers() {
    kicked := 0
    loop 8 {
        if G.stop
            break
        Cap.Grab()
        btns := KickButtons()
        if !btns.Length
            break
        if !kicked {
            LogLine("someone joined the game (" PartyText() ") - pressing KICK")
            SaveSnapshot("someone-joined")
        }
        RejoinStatus("someone joined - pressing KICK")
        ClickAt(btns[1].x, btns[1].y)
        kicked++
        Sleep 900
    }
    if kicked {
        Cap.Grab()
        LogLine("pressed KICK " kicked "x - now " PartyText())
    }
    return kicked
}

; The KICK buttons in the player list of the last screen grab: [{x, y}, ...] (screen spots, top first).
KickButtons() {
    static X := 580, Y := 465, W := 760, H := 370
    out := []
    path := A_Temp "\aotr-farm-kick.png"
    if !Cap.SaveCrop(path, X, Y, W, H)
        return out
    try words := OcrFile(path, "words")
    catch
        return out
    for wd in words
        if RegExMatch(NameKey(wd.text), "^K[ILT]?C[KX]$")     ; KICK (also as KLCK, KCK ...)
            out.Push({x: Round(X + wd.x + wd.w / 2), y: Round(Y + wd.y + wd.h / 2)})
    if (!out.Length && PartyCount() >= 2) {
        ; the text reader can miss the small dark KICK word: look for the gold buttons themselves, in
        ; the column right of the names (only KICK buttons sit there - INVITE is on the left)
        ; (gy, not y: names ignore case, so y would be the static Y above)
        gy := 480, top := 0
        while (gy <= 830) {
            if GoldButtonAt(1267, gy) {
                top := top ? top : gy
            } else if top {
                out.Push({x: 1267, y: Round((top + gy - 4) / 2)}), top := 0
            }
            gy += 4
        }
    }
    return out
}

; Is there a gold button (any brightness - the screen can be dimmed) centred at cx, cy? Samples
; rows above and below the middle, where the button's word isn't.
GoldButtonAt(cx, cy) {
    hits := 0, tot := 0
    for dy in [-12, -6, 6, 12] {
        x := cx - 45
        while (x <= cx + 45) {
            c := Cap.Pixel(x, cy + dy), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            tot++
            if (r >= 40 && r >= g && r - b >= 22)
                hits++
            x += 6
        }
    }
    return hits >= tot * 0.6
}

; "PLAYERS: 2 / 8" from the lobby panel (last grab), for the log.
PartyText() => RegExReplace(ReadText(570, 410, 400, 70, false), "\s+", " ")

; How many players the lobby panel says (last grab), or -1 if it can't be read.
PartyCount() {
    t := RegExReplace(RegExReplace(PartyText(), "[oO]", "0"), "[Il|]", "1")
    return RegExMatch(t, "(\d)\s*/\s*8", &m) ? Integer(m[1]) : -1
}

; Results screen: RETRY says "(votes / players)", like RETRY (0/1). More than 1 player = someone else
; is in this game. Uses the last grab. 0 = couldn't read it.
RetryPlayers() {
    t := ReadText(1060, 820 + RES_DY, 230, 55, false)
    t := RegExReplace(RegExReplace(t, "[oO]", "0"), "[Il|\]]", "1")
    return RegExMatch(t, "\(\s*(\d)\s*/\s*(\d)\s*\)?", &m) && m[2] >= 1 && m[2] <= 8 ? Integer(m[2]) : 0
}

; Roblox's own app (not a game), by its words. Uses the last screen grab.
;   home:     the home page (left bar Home / Moments / Chat, or "Recommended For You")
;   accounts: the "Switch accounts" box Roblox can show when it starts
RobloxAppScreen() {
    try {
        if InStr(NameKey(ReadText(690, 285, 420, 50, false)), "SWITCHACCOUNTS")
            return "accounts"
        top := NameKey(ReadText(0, 0, 1300, 75, false))           ; ROBLOX logo + Search box
        side := NameKey(ReadText(0, 100, 100, 300, false))        ; left bar: Home, Moments, Chat
        n := 0
        for w in ["HOME", "MOMENTS", "CHAT"]
            if InStr(side, w)
                n++
        if !(InStr(top, "ROBLOX") || InStr(top, "SEARCH"))
            return n >= 2 ? "home" : ""          ; a game's own page in the app: the left bar, no top bar
        tabs := NameKey(ReadText(100, 70, 400, 60, false))        ; For you / Charts
        if (n >= 2 || InStr(tabs, "FORYOU") || InStr(tabs, "CHARTS"))
            return "home"
    }
    return ""
}

; Rejoin inside the Roblox app (2026-11-27), so Roblox doesn't have to restart: press AOTR's blue Play
; button - under its tile on the home page, or next to its name on its own game page. If only AOTR's name
; shows, click its picture to open its page (the next look finds Play there).
; Returns "play", "open" or "" (not found - use the game link). grab := false: tests (last picture).
AppPlayAOTR(grab := true) {
    if grab
        Cap.Grab()
    for b in FindBlueButtons() {
        ; the game's name sits just above its Play button (2 lines on a home tile, 1 on its page). The FULL
        ; name: "[BETA] Attack on Titan Tycoon" and other AOT games also say Attack + Titan (user 2026-11-27).
        ; A tile's name is only as wide as its button - don't read the tiles next to it.
        txt := NameKey(ReadText(Max(0, b.x1 - 10), Max(0, b.y1 - 130), b.w < 180 ? b.w + 20 : 560, 130, false))
        if IsAOTRName(txt) {
            LogLine(Format("rejoin: AOTR's Play button in the Roblox app at {}, {} ({}x{})", b.x, b.y, b.w, b.h))
            ClickAt(b.x, b.y)
            return "play"
        }
    }
    ; no Play button: AOTR's name on a tile. Not the top 190 px: a friend's "playing ..." there would join
    ; THEIR server. A friend's label is also cut short ("Attack on Ti..."), so the full name is needed.
    path := A_Temp "\aotr-farm-app.png"
    if !Cap.SaveCrop(path, 80, 190, REF_W - 80, REF_H - 190)
        return ""
    try lines := OcrFile(path, true)
    catch
        return ""
    for tl in lines {
        nk := NameKey(tl.text)
        if !InStr(nk, "ATTACKONTITAN")
            continue
        ; on a narrow tile the name wraps: "Attack on Titan" / "Revolution" on the line under it
        for t2 in lines
            if (t2 != tl && t2.y > tl.y && t2.y - tl.y < 45 && Abs(t2.x - tl.x) < 40)
                nk .= NameKey(t2.text)
        if IsAOTRName(nk) {
            x := Round(80 + tl.x + tl.w / 2), y := Round(190 + tl.y - 60)      ; the game's picture above its name
            LogLine(Format("rejoin: AOTR's tile in the Roblox app at {}, {} - opening its page", x, y))
            ClickAt(x, Max(200, y))
            return "open"
        }
    }
    return ""
}

; Is this (NameKey'd) game name AOTR's? "ATTACKONTITANREVOLUTION" - not Attack on Titan Tycoon & co.
IsAOTRName(k) => InStr(k, "ATTACKONTITANREVOLUTION") && !InStr(k, "TYCOON")

; Roblox's blue buttons (Play) on the last picture: about 90-420 px wide, 20-90 px tall.
; Game page Play = rgb(51, 95, 255), the Play under a home tile = rgb(74, 115, 255).
FindBlueButtons() {
    runs := []
    y := 60
    while (y <= 1070) {
        a := 0, b := 0, last := -100
        x := 60
        while (x <= 1900) {
            c := Cap.Pixel(x, y)
            cr := (c >> 16) & 0xFF, cg := (c >> 8) & 0xFF, cb := c & 0xFF
            if (cb >= 225 && cr <= 110 && cg >= 70 && cg <= 140 && cb - cr >= 130) {
                if (x - last > 40) {                     ; a new stretch (the white triangle leaves a gap)
                    if (b - a >= 90 && b - a <= 420)
                        runs.Push([a, b, y])
                    a := x
                }
                b := x, last := x
            }
            x += 2
        }
        if (b - a >= 90 && b - a <= 420)
            runs.Push([a, b, y])
        y += 3
    }
    btns := []
    for r in runs {
        cx := (r[1] + r[2]) // 2, hit := ""
        for bt in btns
            if (Abs(bt.sumX // bt.n - cx) <= 12 && r[3] - bt.y2 <= 6) {
                hit := bt
                break
            }
        if IsObject(hit)
            hit.y2 := r[3], hit.n += 1, hit.sumX += cx, hit.x1 := Min(hit.x1, r[1]), hit.x2 := Max(hit.x2, r[2])
        else
            btns.Push({x1: r[1], x2: r[2], y1: r[3], y2: r[3], n: 1, sumX: cx})
    }
    out := []
    for bt in btns
        if (bt.n >= 7 && bt.n <= 30)                      ; ~20-90 px tall
            out.Push({x: bt.sumX // bt.n, y: (bt.y1 + bt.y2) // 2, w: bt.x2 - bt.x1, h: bt.y2 - bt.y1, x1: bt.x1, y1: bt.y1})
    return out
}

; AOTR's LOADING screen (map picture + LOADING + a tip). Uses the last screen grab.
LoadingShowing() {
    try return InStr(NameKey(ReadText(780, 965, 360, 60, false)), "LOADING")
    return false
}

; AOTR's DAILY REWARDS box. It pops up over the lobby the first time you join after the daily
; reset (8 AM here), so PLAY can't be pressed until it's gone. Uses the last screen grab.
DailyRewardsShowing() {
    try return InStr(NameKey(ReadText(700, 185, 520, 75, false)), "DAILYREWARD")
    return false
}

; Raid cutscene: a "SKIP [E]" box in the bottom-right corner (with "*penalty applies*" under it).
; Reads the picture Detect() just took. Seen on the owner's screenshot at about 1700-1890, 1005-1050.
SkipShowing() {
    try return InStr(NameKey(ReadText(1660, 990, 255, 75, false)), "SKIP")
    return false
}

; Raid end: the CHESTS screen - big "CHESTS" title at the top, chests with gold OPEN buttons
; (a paid one says "OPEN (561)"), and a gold FINISH button at the bottom.
; The raid CHESTS screen. First by its gold FINISH bar (bottom middle, no text reading needed - Windows
; reads words differently on other PCs and languages), then by the word CHESTS at the top.
ChestsShowing() {
    if FinishBarShowing()
        return true
    try return InStr(NameKey(ReadText(700, 40, 520, 90, false)), "CHESTS")
    return false
}

; The CHESTS screen's FINISH button (TERMINAR, ... - Roblox translates AOTR for players whose Roblox
; language isn't English): a gold bar ~227 px wide centred at x ~960, rows y ~1022-1061. Measured on your
; chest screens, MacroUser's, a friend's clip and a Spanish player's (brighter background) - 217-229 px
; on every row. The lobby's gold WATCH AD label there is at most ~170 px wide. Pixels only, no reading.
FinishBarShowing() {
    rows := 0
    y := 1025
    while (y <= 1058) {
        a := 0, b := 0, last := -100, hit := false
        x := 800
        while (x <= 1120) {
            c := Cap.Pixel(x, y)
            if IsChestGold((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF) {
                if (x - last > 40) {             ; a new stretch (letters leave small gaps)
                    if (b - a >= 200 && b - a <= 260 && Abs((a + b) // 2 - 960) <= 40)
                        hit := true
                    a := x
                }
                b := x, last := x
            }
            x += 2
        }
        if (hit || (b - a >= 200 && b - a <= 260 && Abs((a + b) // 2 - 960) <= 40))
            rows++
        y += 3
    }
    return rows >= 8
}

; The INJURIES list (opened with the HEAL button under the results panel).
InjuriesShowing() {
    ; (after a game the title is at y ~125-235; opened from the lobby it sits lower, ~205-270)
    try return InStr(NameKey(ReadText(680, 125, 560, 170, false)), "INJUR")
    return false
}

; Injured (INJURY PRONE / CHRONIC INJURIES): a gold HEAL button sits under the results panel.
; Press it, press HEAL on every injury in the INJURIES list (each costs gold), close the list with
; the X in the top-right corner, and be back on the results screen. Pictures: debug\*-heal*.png.
; It ONLY presses what it can see right now: HEAL only while the results screen is up and the word
; HEAL is read on the button, the list's HEAL only while the INJURIES list shows, and the X only
; while that list shows. Never a blind click (not during loading, not on another screen).
; Stops pressing when a press changes nothing twice (not enough gold?). Returns true when done.
; waitMs: keep looking this long - the HEAL button can show up a moment after the results do
; (after a raid's chests it comes late), so the macro waits before pressing Retry.
HealInjuries(waitMs := 0) {
    btn := ""
    t0 := A_TickCount
    loop {
        if G.stop
            return false
        btn := HealButtonNow(A_Index > 1)
        if IsObject(btn)
            break
        if (btn = "gone")                       ; not on the results any more (Retry, loading ...)
            return true
        if (A_TickCount - t0 >= waitMs)
            return true
        Sleep 300
    }
    Status("Healing injuries")
    LogLine(Format("heal: HEAL button under the results at {}, {}", btn.x, btn.y))
    SaveSnapshot("heal")
    opened := false
    loop 3 {
        if (A_Index > 1) {                      ; press again only if HEAL is still really there
            again := HealButtonNow(true)
            if !IsObject(again)
                break
            btn := again
        }
        ClickAt(btn.x, btn.y)
        t1 := A_TickCount
        while (A_TickCount - t1 < 4000) {
            if G.stop
                return false
            Sleep 300
            Cap.Grab()
            if InjuriesShowing() {
                opened := true
                break 2
            }
        }
    }
    if !opened {
        LogLine("heal: the INJURIES list didn't open")
        SaveSnapshot("heal-stuck")
        return false
    }
    healed := HealList()
    if (healed < 0)
        return false
    SaveSnapshot("heal-done")
    ; close the list: the X in the top-right corner - only while the list is on screen
    loop 10 {
        if G.stop
            return false
        s := Detect()
        if s.results {
            LogLine("heal: done (" healed " pressed) - back on the results")
            return true
        }
        if InjuriesShowing() {
            ClickAt(1862, 50)
            Sleep 1200
        } else
            Sleep 400
    }
    LogLine("heal: couldn't get back to the results screen")
    SaveSnapshot("heal-stuck")
    return false
}

; The INJURIES list is open: press HEAL on every injury in it (each costs gold), one at a time,
; looking again after each press. Stops when none are left, the list closes, or a press changes
; nothing twice (not enough gold?). Returns how many it pressed, or -1 when stopped (F7).
HealList() {
    healed := 0, stuck := 0, before := -1
    loop 12 {
        if G.stop
            return -1
        Cap.Grab()
        if !InjuriesShowing()                   ; the list closed by itself: nothing to press here
            break
        heals := []
        for bt in FindGoldButtons(180, 1000, true)
            if InStr(bt.text, "HEAL")
                heals.Push(bt)
        if !heals.Length
            break
        if (heals.Length >= before && before >= 0 && ++stuck >= 2) {
            LogLine("heal: pressing HEAL changes nothing - not enough gold? Leaving it.")
            break
        }
        before := heals.Length
        LogLine(Format("heal: healing ({} left) - pressing HEAL at {}, {}", heals.Length, heals[1].x, heals[1].y))
        ClickAt(heals[1].x, heals[1].y)
        healed++
        Sleep 1500
    }
    return healed
}

; The AOTR lobby (PLAY + SWITCH LOBBY) when you're injured: a gold HEAL button above SWITCH LOBBY,
; the red injury icons next to it. The farm heals on the results screen, but a game that runs out of
; time never gets there - so after rejoins the injuries pile up (INJURY PRONE / CHRONIC INJURIES) and
; you deal less damage. This heals them in the lobby: HEAL, every HEAL in the INJURIES list, then the
; X. Only presses what it sees right now. Returns true when it opened the list.
LobbyHeal() {
    if !LobbyHealShowing()
        return false
    RejoinStatus("healing injuries")
    LogLine("heal: HEAL button in the lobby")
    SaveSnapshot("lobby-heal")
    opened := false
    loop 3 {
        if (A_Index > 1 && !LobbyHealShowing(true))
            break
        ClickAt(BTN.lobbyHeal*)
        t1 := A_TickCount
        while (A_TickCount - t1 < 4000) {
            if G.stop
                return false
            Sleep 300
            Cap.Grab()
            if InjuriesShowing() {
                opened := true
                break 2
            }
        }
    }
    if !opened {
        LogLine("heal: the INJURIES list didn't open from the lobby")
        SaveSnapshot("lobby-heal-stuck")
        return false
    }
    healed := LobbyHealList()
    if (healed < 0)
        return true
    SaveSnapshot("lobby-heal-done")
    ; no X to press here (that corner is the lobby's top bar): the rejoin goes back to PLAY from this
    ; page by itself ("lobby menu is on another page")
    LogLine("heal: done in the lobby (" healed " pressed)")
    return true
}

; The INJURIES list opened from the lobby: one row per injury, its HEAL button at x 1200 and
; y 331 / 495 / 660 / 824 / 989. After each HEAL the game shows "Healed 'Eyes' injury!" and darkens
; the whole screen for a moment, and the button under the mouse turns darker (hover) - so this looks
; at those spots by colour: "button" (bright or hovered gold), "dim" (gold under the message) or
; "empty". It presses the top button, moves the mouse away, waits out the message, and goes on until
; no button is left. Returns how many it pressed, or -1 when stopped (F7).
LobbyHealList() {
    static ROWS := [331, 495, 660, 824, 989]
    healed := 0, lastN := -1, same := 0, dimSince := 0
    loop 30 {
        if G.stop
            return -1
        Cap.Grab()
        btns := [], dim := 0
        for ry in ROWS {
            st := HealSpot(1200, ry)
            if (st = "button")
                btns.Push(ry)
            else if (st = "dim")
                dim++
        }
        if btns.Length {
            dimSince := 0
            if (lastN >= 0 && btns.Length >= lastN && ++same >= 2) {
                LogLine("heal: pressing HEAL changes nothing - not enough gold? Leaving it.")
                break
            }
            if (btns.Length < lastN)
                same := 0
            lastN := btns.Length
            LogLine(Format("heal: healing ({} left) - pressing HEAL at 1200, {}", btns.Length, btns[1]))
            ClickAt(1200, btns[1])
            healed++
            if !DRY_RUN
                MoveTo(400, 1000, 0)                ; off the buttons (a hovered one looks darker)
            Sleep 1500
            continue
        }
        if dim {                                    ; the "Healed ..." message is up: wait it out
            dimSince := dimSince ? dimSince : A_TickCount
            if (A_TickCount - dimSince > 8000)
                break
            Sleep 400
            continue
        }
        break                                       ; no buttons, nothing dimmed: all healed
    }
    return healed
}

; What's at a HEAL spot of the lobby INJURIES list (last grab): "button", "dim" or "empty".
; (bright gold ~133,114,62 / hovered ~79,70,46 / under the message ~33,28,15 / empty row: no gold)
HealSpot(cx, cy) {
    sr := 0, sg := 0, sb := 0, n := 0
    for dy in [-14, -8, 8, 14] {
        x := cx - 90
        while (x <= cx + 95) {
            c := Cap.Pixel(x, cy + dy)
            sr += (c >> 16) & 0xFF, sg += (c >> 8) & 0xFF, sb += c & 0xFF, n++
            x += 10
        }
    }
    r := sr / n, g := sg / n, b := sb / n
    if (r >= 60 && r - b >= 25 && r >= g && g >= b)
        return "button"
    if (r >= 20 && g - b >= 8 && r - b >= 10)
        return "dim"
    return "empty"
}

; Is the lobby's HEAL button showing (above SWITCH LOBBY)? grab: take a new picture first.
LobbyHealShowing(grab := false) {
    if grab
        Cap.Grab()
    ; a bright gold button at x 30-140 on y 790 / 808 (the word sits between) ...
    gold := 0, tot := 0
    for y in [790, 808] {
        x := 32
        while (x <= 138) {
            c := Cap.Pixel(x, y), r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            tot++
            if (r > 190 && g > 140 && b < 150 && r - b > 60)
                gold++
            x += 6
        }
    }
    ; ... with the red injury icons right of it
    red := 0, x := 150
    while (x <= 330) {
        c := Cap.Pixel(x, 799)
        if (((c >> 16) & 0xFF) > 90 && ((c >> 8) & 0xFF) < 40 && (c & 0xFF) < 40)
            red++
        x += 3
    }
    if (gold >= tot * 0.6 && red >= 4)
        return true
    try return InStr(NameKey(ReadText(0, 740, 360, 120, false)), "HEAL")    ; (a smaller box misreads it)
    return false
}

; The HEAL button under the results panel, if it's there RIGHT NOW: {x, y}. "gone" when the results
; screen isn't showing (so nothing gets pressed during loading or on another screen), "" when the
; results show without HEAL. grab: take a new picture first.
HealButtonNow(grab := true) {
    s := Detect(grab)
    if !s.results
        return "gone"
    for bt in FindGoldButtons(885, 960)        ; below where LEAVE / MODIFIERS / RETRY end
        if InStr(bt.text, "HEAL")
            return bt
    if (s.dy < 0) {
        ; the panel is pushed up (HEAL makes room for itself): read the word at its usual spot
        txt := ""
        try txt := NameKey(ReadText(560, 860, 230, 56, false))
        if InStr(txt, "HEAL")
            return {x: 672, y: 888, text: "HEAL"}
    }
    return ""
}

; Wait until the results panel stops moving (it grows in after a raid's chests; reading it
; half-grown misreads the numbers). Compares the reward rows on two grabs 250 ms apart.
; Returns true when it held still, false after maxMs.
WaitPanelStill(maxMs := 3500) {
    t0 := A_TickCount, last := "", still := 0
    loop {
        Cap.Grab()
        cur := []
        y := 590
        while (y <= 800) {
            x := 600
            while (x <= 1320) {
                c := Cap.Pixel(x, y)
                cur.Push(((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF))
                x += 9
            }
            y += 7
        }
        if IsObject(last) {
            d := 0
            for i, v in cur
                d += Abs(v - last[i])
            if (d / cur.Length < 2) {
                if (++still >= 2)
                    return true
            } else
                still := 0
        }
        last := cur
        if (A_TickCount - t0 >= maxMs || G.stop)
            return false
        Sleep 250
    }
}

; Gold buttons between y1 and y2 (OPEN, OPEN (561), FINISH, CLAIM ...), found by colour and read
; with OCR: [{x, y, w, text}] top to bottom, text = letters only ("OPEN", "FINISH").
; Chest-screen gold by its PROPORTIONS (green ~0.86 x red, blue ~0.48 x red on the real buttons), so a
; darker, brighter, washed-out or tinted picture still matches. Only used on the CHESTS screen.
IsChestGold(cr, cg, cb) => cr > 140 && cg * 100 >= cr * 72 && cg * 100 <= cr * 108 && cb * 100 <= cr * 76 && cr - cb > 50

FindGoldButtons(y1 := 560, y2 := 1075, dim := false, chest := false) {
    runs := []
    y := y1
    while (y <= y2) {
        a := 0, b := 0, last := -100
        x := 40
        while (x <= 1880) {
            c := Cap.Pixel(x, y)
            cr := (c >> 16) & 0xFF, cg := (c >> 8) & 0xFF, cb := c & 0xFF
            if (chest ? IsChestGold(cr, cg, cb)
                    : dim ? (cr > 140 && cg > 100 && cb < 175 && cr - cb > 60)    ; darker gold (INJURIES list)
                    : (cr > 200 && cg > 150 && cb < 175 && cr - cb > 75)) {   ; gold, incl. the lighter middle
                if (x - last > 40) {                     ; a new stretch (letters leave small gaps)
                    if (b - a >= 100 && b - a <= 330)
                        runs.Push([a, b, y])
                    a := x
                }
                b := x, last := x
            }
            x += 2
        }
        if (b - a >= 100 && b - a <= 330)
            runs.Push([a, b, y])
        y += 3
    }
    ; stack the stretches into buttons (same middle, rows next to each other)
    btns := []
    for r in runs {
        cx := (r[1] + r[2]) // 2, hit := ""
        for bt in btns
            if (Abs(bt.sumX // bt.n - cx) <= 20 && r[3] - bt.y2 <= 9) {
                hit := bt
                break
            }
        if IsObject(hit)
            hit.y2 := r[3], hit.n += 1, hit.sumX += cx, hit.x1 := Min(hit.x1, r[1]), hit.x2 := Max(hit.x2, r[2])
        else
            btns.Push({x1: r[1], x2: r[2], y1: r[3], y2: r[3], n: 1, sumX: cx})
    }
    out := []
    for bt in btns {
        if (bt.n < 5)                                    ; under ~15 px tall: not a button
            continue
        txt := ""
        try txt := NameKey(ReadText(bt.x1 - 8, bt.y1 - 10, bt.x2 - bt.x1 + 16, bt.y2 - bt.y1 + 20, false))
        out.Push({x: bt.sumX // bt.n, y: (bt.y1 + bt.y2) // 2, w: bt.x2 - bt.x1, text: txt})
    }
    return out
}

; Open every chest, THEN press FINISH. The screen fades in first, so it waits a moment before the
; first OPEN. After OPEN the chest must really open (the CHESTS screen goes away while it opens);
; if it doesn't within 4 s, the press didn't count (pressed too early, or the game hung) and that
; OPEN is pressed again - CHEST_TRIES times at most (Raids page, "Chest tries"). A chest that opened is never pressed again (the paid one
; costs something). A gold button under a chest whose word can't be read counts as OPEN too.
; While a chest is open it presses a gold CONTINUE / OK / CLAIM-type button if one shows.
; Pictures of each step: debug\*-chest*.png.
; Returns "results", "done" (FINISH pressed, screen gone), "stop", "crash" or "timeout".
HandleChests() {
    static goOn := ["CONTINUE", "OK", "CLAIM", "COLLECT", "CLOSE", "NEXT", "DONE", "GOTIT"]
    Status("Raid chests - opening every chest")
    LogLine("raid: CHESTS screen")
    SaveSnapshot("chests")
    presses := Map()                      ; button spot (40 px steps) -> times its OPEN was pressed
    done := Map()                         ; button spot -> that chest really opened
    pending := "", pendingAt := 0         ; the spot just pressed, waiting for it to open
    nOpen := 0, finishes := 0, awaySince := 0, awayShot := false, settled := false, noneSince := 0
    deadline := A_TickCount + 120000
    loop {
        if G.stop
            return "stop"
        if IsHeld()
            deadline += PauseHold()
        if (Detect().state = "results")
            return "results"
        if Crashed()
            return "crash"
        if (A_TickCount >= deadline) {
            SaveSnapshot("chests-stuck")
            return "timeout"
        }
        if !ChestsShowing() {
            if (finishes)                 ; FINISH pressed and the screen is gone
                return "done"
            ; a chest is opening / showing what was inside
            if !awaySince
                awaySince := A_TickCount
            if (pending != "" && A_TickCount - awaySince >= 700) {   ; gone 0.7 s: the chest pressed is opening
                LogLine("raid: chest opened (the CHESTS screen went away)")
                done[pending] := true
                pending := ""
            }
            settled := false, noneSince := 0     ; when CHESTS comes back it fades in again: wait again
            if (!awayShot && A_TickCount - awaySince >= 1500) {
                awayShot := true
                SaveSnapshot("chest-opened")
            }
            for bt in FindGoldButtons(300, 1075, false, true)
                for w in goOn
                    if InStr(bt.text, w) {
                        LogLine("raid: chest - pressing " bt.text)
                        ClickAt(bt.x, bt.y)
                        Sleep 1200
                        continue 3
                    }
            Sleep 400
            continue
        }
        awaySince := 0, awayShot := false
        if !settled {                     ; the chests are still fading in: an OPEN pressed now may not count
            settled := true
            Sleep (nOpen ? 1000 : 1500)
            continue
        }
        if (pending != "") {
            if (A_TickCount - pendingAt < 4000) {     ; give the chest time to start opening
                Sleep 300
                continue
            }
            LogLine("raid: that chest didn't open - " (presses[pending] < CHEST_TRIES ? "pressing its OPEN again" : "giving up on it"))
            if (presses[pending] >= CHEST_TRIES)
                done[pending] := true
            pending := ""
        }
        btns := FindGoldButtons(560, 1075, false, true)
        target := ""
        for bt in btns {
            spot := Round(bt.x / 40)
            if (done.Has(spot) || presses.Get(spot, 0) >= CHEST_TRIES || InStr(bt.text, "FINISH"))
                continue
            ; OPEN / OPEN (517) - or ANY gold button right under a chest (y 680-840): the word is only
            ; for the log. Windows reads text differently on other PCs (language, RDP), and a misread
            ; small "OPEN" once made Duck skip the free chest and press FINISH.
            if (InStr(bt.text, "OPEN") || (bt.y >= 680 && bt.y <= 840)) {
                target := bt
                break
            }
        }
        if IsObject(target) {
            spot := Round(target.x / 40)
            presses[spot] := presses.Get(spot, 0) + 1
            if (presses[spot] = 1)
                nOpen++
            Status("Raid chests - opening chest " nOpen)
            LogLine(Format("raid: chest {} - pressing {} at {}, {}{}", nOpen, target.text = "" ? "(gold button)" : target.text
                , target.x, target.y, presses[spot] > 1 ? " (try " presses[spot] ")" : ""))
            ClickAt(target.x, target.y)
            if !DRY_RUN
                MoveTo(960, 300, 0)       ; mouse off the button, so the next look isn't of a hovered one
            pending := spot, pendingAt := A_TickCount, noneSince := 0
            continue
        }
        ; no OPEN left to press - make sure on a second look a second later before FINISH
        if (!finishes && !noneSince) {
            noneSince := A_TickCount
            Sleep 300
            continue
        }
        if (!finishes && A_TickCount - noneSince < 1000) {
            Sleep 300
            continue
        }
        ; every OPEN pressed: FINISH
        fin := ""
        for bt in btns
            if InStr(bt.text, "FINISH")
                fin := bt
        finishes++
        if (finishes = 1) {
            seen := ""
            for bt in btns
                seen .= (seen = "" ? "" : ", ") (bt.text = "" ? "(no word)" : bt.text) " at " bt.x "," bt.y
            LogLine("raid: chests done (" nOpen " pressed, " done.Count " opened) - pressing FINISH · buttons seen: " (seen = "" ? "none" : seen))
            SaveSnapshot("chests-done")
        }
        Status("Raid chests - pressing FINISH")
        ClickAt(IsObject(fin) ? fin.x : 960, IsObject(fin) ? fin.y : 1041)
        Sleep 2000
    }
}

; The gold CLAIM button under today's reward. It moves with the day (DAY 1 ... DAY 7), so it's
; found by its colour: a gold bar about 120 px wide (dark letters in the middle) that is at
; least 12 px tall. The tile frames are gold too, but only thin lines. Returns [x, y] or "".
FindClaimButton() {
    hits := []
    y := 470
    while (y <= 860) {
        spanA := 0, spanB := 0, lastGold := -100
        x := 400
        while (x <= 1520) {
            c := Cap.Pixel(x, y)
            cr := (c >> 16) & 0xFF, cg := (c >> 8) & 0xFF, cb := c & 0xFF
            if (cr > 200 && cg > 150 && cb < 130 && cr - cb > 100) {
                if (x - lastGold > 60) {                 ; new stretch (letters leave gaps of ~40 px)
                    if (spanB - spanA >= 90 && spanB - spanA <= 170)
                        break
                    spanA := x
                }
                spanB := x, lastGold := x
            }
            x += 2
        }
        if (spanB - spanA >= 90 && spanB - spanA <= 170)
            hits.Push([(spanA + spanB) // 2, y])
        y += 3
    }
    ; at least 5 rows (12+ px) of the same bar
    for i, a in hits {
        n := 0, sumX := 0, sumY := 0
        for b in hits
            if (Abs(b[1] - a[1]) <= 12 && b[2] >= a[2] && b[2] - a[2] <= 36)
                n++, sumX += b[1], sumY += b[2]
        if (n >= 5)
            return [sumX // n, sumY // n]
    }
    return ""
}

; Claim today's reward, then get the box out of the way. Called again and again by the rejoin
; until the box is gone; "tries" counts the calls, so each one tries something different.
HandleDailyRewards(&tries) {
    tries++
    if (tries = 1)
        SaveSnapshot("daily-rewards")
    xy := FindClaimButton()
    if (xy && tries <= 6) {
        RejoinStatus("daily rewards - claiming today's reward")
        ClickAt(xy*)
        Sleep 2500
        return
    }
    ; nothing left to claim - close the box: click beside it, then GEAR UP (the page with PLAY),
    ; then another tab and back to GEAR UP
    RejoinStatus("daily rewards - closing the box")
    if (tries <= 2)
        SaveSnapshot("daily-rewards-close")
    switch Mod(tries, 3) {
        case 1: ClickAt(160, 620)
        case 2: ClickAt(90, 83)
        default:
            ClickAt(253, 83)
            Sleep 1200
            ClickAt(90, 83)
    }
    Sleep 1500
}

; In the Switch accounts box, the row with the tick is the account already in use.
TickedAccountY() {
    y := 345
    while (y <= 660) {
        c := Cap.Pixel(1210, y)
        if (((c >> 16) & 0xFF) > 200 && ((c >> 8) & 0xFF) > 200 && (c & 0xFF) > 200)
            return y + 12                   ; first white row is the top of the tick circle
        y += 3
    }
    return 0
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

; Find modifier names in the list with Windows' text reader. Works on any screen size (the
; picture patterns in MOD_LABELS were taken at 1920x1080 and miss on smaller screens, where the
; game draws the letters at another size). Returns Map(name -> y of its tick box centre).
FindModsByText(names) {
    static X := MOD_BOX_X + 36, Y := 462, W := 620, H := 400
    out := Map()
    path := A_Temp "\aotr-farm-mods.png"
    if !Cap.SaveCrop(path, X, Y, W, H)
        return out
    try lines := OcrFile(path, true)
    catch
        return out
    for tl in lines {
        if (tl.x > 70 || tl.h < 12)            ; names start right after the box (descriptions are further in)
            continue
        for name in names
            if (!out.Has(name) && SameName(tl.text, name))
                out[name] := Round(Y + tl.y + tl.h / 2 + MOD_TEXT_DY)
    }
    return out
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
    appTries := 0                         ; looks for AOTR's Play button inside the Roblox app (max 3)
    appScrolls := 0                       ; times it scrolled the Roblox app page to find AOTR (max 4)
    launchedAt := 0
    lastName := ""
    lastChange := A_TickCount
    menuLook := 0, menuFixes := 0         ; for getting out of the lobby menu (EQUIPMENT, INVENTORY ...)
    raidPicks := 0, diffClicks := 0, raidModOpens := 0
    kickRounds := 0                       ; times it found someone in the lobby and kicked them
    lobbyHeals := 0                       ; times it healed injuries in the lobby (HEAL by SWITCH LOBBY)
    dailyTries := 0                       ; for the DAILY REWARDS box
    vipTries := 0                         ; times it typed your VIP code on the title menu
    vipOk := false                        ; your VIP code took it to your VIP lobby
    loadingSince := 0                     ; when the LOADING screen showed up (0 = not showing)

    ReleaseAll()
    if !RobloxRunning() {
        LaunchGame()
        launchedAt := A_TickCount
    } else {
        ActivateRoblox()
        first := Classify().name
        ; in the AOTR lobby menu there's no game to leave - just go back to its PLAY screen (below)
        if DisconnectPopup() {
            RejoinStatus("disconnected - restarting Roblox")
            CloseRoblox()
            launchedAt := 0
        } else if LoadingShowing() {
            RejoinStatus("loading screen is frozen - restarting Roblox")
            CloseRoblox()
            launchedAt := 0
        } else if (first = "unknown" && (DailyRewardsShowing() || LobbyMenuShowing())) {
            RejoinStatus("in the lobby menu")
        } else if (first = "results" || first = "mission" || first = "unknown") {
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
        if (name = "unknown" && DisconnectPopup()) {
            RejoinStatus("disconnected - restarting Roblox")
            Notify("Got **disconnected** from Roblox - restarting it and joining back.", SaveShot("disconnected", false), "warn")
            CloseRoblox()
            lastName := ""
            continue
        }
        ; the DAILY REWARDS box over the lobby (after the daily reset) blocks PLAY
        if ((name = "unknown" || name = "lobby") && DailyRewardsShowing())
            name := "daily"
        if (name != lastName) {
            lastName := name
            lastChange := A_TickCount
        }
        if (A_TickCount - lastChange > STUCK_MS) {
            if restarted
                return "fail"
            RejoinStatus("stuck on '" name "' - restarting Roblox")
            SaveSnapshot("stuck-" name)       ; picture in the debug folder, to see what screen it was
            Notify("Joining back was stuck on the **" name "** screen for " STUCK_MS // 1000 " s - restarting Roblox.", SaveShot("stuck"), "warn")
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
                ; Roblox home page: first press AOTR's Play inside the app (Roblox stays open, same login).
                ; Not found -> open AOTR with its game link; if that hasn't worked after 2 tries,
                ; restart Roblox and launch fresh.
                if (appTries < 3) {
                    appTries++
                    r := AppPlayAOTR()
                    if (r = "play") {
                        RejoinStatus("Roblox app - pressing Play on AOTR")
                        launchedAt := A_TickCount
                        if (WaitScreenGone("home", 25000) = "gone")
                            appTries := 0, appScrolls := 0    ; it worked - the next time tries the app again too
                        continue
                    } else if (r = "open") {
                        RejoinStatus("Roblox app - opening AOTR's page")
                        Sleep 2500
                        continue
                    }
                    if (appScrolls < 4) {             ; not on screen: scroll the page down and look again
                        appScrolls++, appTries--          ; (a scroll isn't a failed try)
                        RejoinStatus("Roblox app - scrolling to find AOTR")
                        LogLine(Format("rejoin: AOTR isn't on the Roblox app page - scrolling down ({}/4)", appScrolls))
                        AppScroll()
                        continue
                    }
                    LogLine("rejoin: AOTR's Play button isn't on the Roblox app page, even after scrolling - using the game link")
                    appTries := 3
                }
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

            case "accounts":
                ; Roblox asks which account to use - keep the one that's ticked (the current one)
                RejoinStatus("Switch accounts box - keeping the current account")
                ty := TickedAccountY()
                if ty
                    ClickAt(960, ty)
                else
                    ClickAt(1205, 309)          ; no tick seen - close the box
                Sleep 1500

            case "slot":
                RejoinStatus("selecting Slot A")
                ClickStep("slot", BTN.slotA)
            case "title":
                if (VIP_CODE != "" && vipTries < 1) {        ; your VIP server first (once per rejoin)
                    vipTries++
                    vr := VipJoin()
                    if (vr = "gone") {
                        vipOk := true
                        SetServer("vip")
                    }
                    if (vr = "gone" || vr = "stop")
                        continue
                }
                RejoinStatus("pressing PLAY")
                SetServer(vipOk ? "vip" : "normal")
                ClickStep("title", BTN.titlePlay)
            case "lobbytrade":
                RejoinStatus("choosing LOBBY")
                ClickStep("lobbytrade", BTN.lobbyTile)
            case "daily":
                HandleDailyRewards(&dailyTries)
            case "lobby":
                if (lobbyHeals < 2 && LobbyHealShowing()) {   ; injured: heal first (twice at most)
                    lobbyHeals++
                    LobbyHeal()
                    continue
                }
                RejoinStatus("pressing PLAY in the lobby")
                ClickStep("lobby", BTN.lobbyPlay)
            case "mode":
                if IsRaid() {
                    RejoinStatus("choosing RAIDS")
                    ClickStep("mode", BTN.raids)
                } else {
                    RejoinStatus("choosing MISSIONS")
                    ClickStep("mode", BTN.missions)
                }
            case "raidmap":
                if !IsRaid() {
                    RejoinStatus("raid menu is open - going back")
                    ClickStep("raidmap", BTN.raidBack)
                } else if (!InStr(NameKey(ReadText(440, 290, 700, 80, false)), NameKey(RAID_NAME)) && raidPicks < 3) {
                    raidPicks++
                    RejoinStatus("choosing " RAID_NAME)
                    ClickAt(RAID_SPOTS[RAID_NAME]*)
                    Sleep 900
                } else if (!RaidDiffShowing(ReadText(540, 455, 520, 60, false)) && diffClicks < 12) {
                    ; the game starts on FREEDOM: Female stays there (right first), Colossal goes left
                    ; to ABERRANT. 6 clicks the raid's way first; if that runs out, the other way
                    diffClicks++
                    RejoinStatus("setting the difficulty to " RAID_DIFF)
                    ClickAt(((diffClicks <= 6) = (RaidSet().dir > 0) ? BTN.diffRight : BTN.diffLeft)*)
                    Sleep 700
                } else {
                    RejoinStatus("choosing " RAID_NAME " > CREATE")
                    ClickStep("raidmap", BTN.raidCreate)
                }
            case "raidparty":
                ; START under the game's picture, but no PLAYERS panel. Also shows for a moment while
                ; the modifier list fades out (missions too), so look again before doing anything.
                Sleep 700
                if (Classify().name != "raidparty")
                    continue
                if (!modsDone && raidModOpens < 2) {
                    raidModOpens++
                    RejoinStatus("opening MODIFIERS")
                    ClickStep("raidparty", BTN.modifiers)
                } else {
                    if !modsDone {
                        LogLine("raid: couldn't open the modifier list - starting with what's ticked")
                        modsDone := true
                    }
                    RejoinStatus("pressing START")
                    ClickAt(BTN.raidStart*)
                    if (WaitScreenGone("raidparty", 8000) = "gone")
                        return "ok"
                }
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
                    if (kickRounds < 3 && KickPlayers()) {   ; someone joined: kicked - look again first
                        kickRounds++                         ; (3 rounds max, so a misread can't block START)
                        continue
                    }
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
                        Notify("Couldn't tick every modifier (" ModTargets() ") - starting anyway. A picture is in the debug folder.", "", "warn")
                        modsDone := true
                    } else {
                        RejoinStatus("modifiers not confirmed - reopening the list")
                    }
                }
                ClickStep("mods", BTN.back)

            default:   ; loading or a screen it doesn't know
                ; the same LOADING screen for 35 s straight = the game is frozen, Leave won't work.
                ; (Timed from when LOADING showed up - joining the lobby shows it for ~10-15 s.)
                if LoadingShowing() {
                    if !loadingSince
                        loadingSince := A_TickCount
                    if (A_TickCount - loadingSince > 35000 && !restarted) {
                        RejoinStatus("loading screen is frozen - restarting Roblox")
                        SaveSnapshot("load-stuck")
                        RestartRoblox()
                        restarted := true
                        launchedAt := A_TickCount
                        leftAt := 0
                        loadingSince := 0
                        lastName := ""
                        continue
                    }
                    Sleep 300
                    continue
                }
                loadingSince := 0
                ; The AOTR lobby menu can be open on another page (EQUIPMENT, INVENTORY ...) - e.g. when
                ; the lobby remembers the last page. Close any open list and click
                ; GEAR UP (the page with PLAY); if that doesn't do it, click the EQUIPMENT tab to close it.
                ; Only once the screen has been unknown for a while: the top tabs show on every lobby
                ; screen, so a screen still fading in (right after a click) would look like this too.
                if (A_TickCount - menuLook > 2500 && A_TickCount - lastChange > 2500) {
                    menuLook := A_TickCount
                    if LobbyMenuShowing() {
                        menuFixes++
                        if (menuFixes = 1)
                            SaveSnapshot("lobby-other-page")      ; what it saw, for fixing it if it was wrong
                        RejoinStatus("lobby menu is on another page - going back to PLAY")
                        if ListOpen(PERK_UI)
                            ClickAt(PERK_UI.close*), Sleep(800)
                        else if ListOpen(ART_L)
                            ClickAt(ART_L.close*), Sleep(800)
                        ClickAt(Mod(menuFixes, 3) = 0 ? 413 : 82, 83)     ; GEAR UP, GEAR UP, EQUIPMENT, ...
                        Sleep 1200
                    }
                }
                Sleep 300
        }
    }
}

RejoinStatus(text) => Status("Rejoin: " text)

RobloxRunning() => WinExist("ahk_exe RobloxPlayerBeta.exe")

ClickAt(x, y) {
    if DRY_RUN {                           ; tests: no real clicks (a --videosim notes where it would click)
        if (IsSet(VSIM) && VSIM.t0)
            LogLine(Format("(test) would click {}, {}", x, y))
        return
    }
    ActivateRoblox()
    OVPass()
    MoveTo(x - 8, y, 0)
    Sleep 60
    MoveTo(x, y, 0)
    Sleep 60
    Send("{LButton down}")
    Sleep 70
    Send("{LButton up}")
    OVPass()
}

; While Duck clicks the game, the box's buttons let every click through (a bot click never lands on Stop).
; Called before and after each click; the buttons work again 400 ms after the last one.
OVPass() {
    global OVS
    if !OVT
        return
    OVS.passUntil := A_TickCount + 400
    if !OVS.pass {
        OVS.pass := true
        try WinSetExStyle("+0x20", "ahk_id " OVT.Hwnd)
    }
    SetTimer(OVPassEnd, -450)
}
OVPassEnd() {
    global OVS
    if (A_TickCount < OVS.passUntil) {
        SetTimer(OVPassEnd, -100)
        return
    }
    OVS.pass := false
    try WinSetExStyle("-0x20", "ahk_id " OVT.Hwnd)
}

; ---- VIP server -------------------------------------------------------------------------
; The AOTR title menu has a VIP SERVERS box (bottom left, white code box over a gold GENERATE).
; It only shows after pressing CODES (the menu button under AFK ZONE). Then click the box, type your code and press Enter: the game takes you to that VIP lobby (+5% luck).
; Never presses GENERATE (that makes a new code). Types it even when the box already shows the code
; (the box may always show your own code). Returns "gone" (left the title menu), "nobox", "timeout" or "stop".
VipJoin() {
    RejoinStatus("joining your VIP server")
    if !VipBoxShowing() {                          ; the box is hidden until CODES is pressed
        LogLine("VIP: pressing CODES to open the VIP SERVERS box")
        ClickAt(960, 850)
        loop 16 {                                  ; up to 4 s for the box to show up
            Sleep 250
            if G.stop
                return "stop"
            Cap.Grab()
            if VipBoxShowing()
                break
        }
    }
    if !VipBoxShowing() {
        LogLine("VIP: no VIP SERVERS box after pressing CODES - pressing PLAY")
        SaveSnapshot("vip-nobox")
        return "nobox"
    }
    LogLine("VIP: typing your code in VIP SERVERS and pressing Enter (the box showed "
        . (VipSame(VipBoxText(), VIP_CODE) ? "your code" : "something else") " before)")
    ClickAt(168, 973)
    Sleep 500
    if !DRY_RUN {
        for key in ["End", "BS 24", "Delete 24"]       ; clear what's in the box
            Send("{" key "}"), Sleep(60)
        for ch in StrSplit(VIP_CODE)
            Send("{" ch "}"), Sleep(60)
        Sleep 300
        Send("{Enter down}"), Sleep(80), Send("{Enter up}")
    }
    r := WaitScreenGone("title", 15000)
    if (r = "gone")
        LogLine("VIP: left the title menu - going to your VIP lobby")
    else if (r = "timeout") {
        LogLine("VIP: the code didn't take it anywhere - check the code on the Rejoin page. Pressing PLAY.")
        SaveSnapshot("vip-code")
    }
    return r
}

; Which lobby it joined through (for the small box, Discord updates and the log).
SetServer(kind) {
    if (G.server != kind)
        LogLine("server: joining through " (kind = "vip" ? "your VIP server" : "a normal server"))
    G.server := kind
}

ServerText() => G.server = "vip" ? "VIP" : G.server = "normal" ? "Normal" : "Not known yet (shows after it joins back)"

; The white code box (x 62-274, y 960-987 on 1920x1080) with the gold GENERATE button under it.
VipBoxShowing() {
    white := 0, tot := 0
    for gy in [963, 984] {
        x := 84
        while (x <= 252) {
            c := Cap.Pixel(x, gy), tot++
            if (((c >> 16) & 0xFF) >= 200 && ((c >> 8) & 0xFF) >= 200 && (c & 0xFF) >= 200)
                white++
            x += 8
        }
    }
    return white >= tot * 0.6 && GoldButtonAt(168, 1019)
}

VipBoxText() {
    try return ReadText(58, 952, 226, 42, false)
    return ""
}

; Same code? OCR mixes up 0/O, 1/I/L, 5/S, 8/B - so those count as the same.
VipSame(a, b) {
    Key(t) => StrReplace(StrReplace(StrReplace(StrReplace(StrReplace(StrReplace(StrUpper(RegExReplace(t, "[^A-Za-z0-9]")), "O", "0"), "I", "1"), "L", "1"), "S", "5"), "B", "8"), "Z", "2")
    return b != "" && Key(a) = Key(b)
}

VipClean(v) => SubStr(RegExReplace(Trim(v), "[^A-Za-z0-9]"), 1, 32)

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
    want := ""
    for name in targets
        want .= (want = "" ? "" : ", ") name
    LogLine("modifiers: want " want)
    MoveTo(BTN.modScroll*)          ; hover the list so wheel scrolls reach it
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
        byText := ""                          ; the text reader, asked once per scroll position if needed
        for name in targets {
            if done.Has(name)
                continue
            y := MOD_LABELS.Has(name) ? FindModLabel(MOD_LABELS[name]) : 0
            if !y {                           ; pattern missed (other screen sizes): read the names instead
                if !IsObject(byText)
                    byText := FindModsByText(targets)
                y := byText.Get(name, 0)
            }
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
    if IsRaid() {
        ; the recorded fallback layout is the Outskirts list - it doesn't fit the raid list
        missing := ""
        for name in targets
            if !done.Has(name)
                missing .= (missing = "" ? "" : ", ") name
        LogLine("modifiers: raid list - not found: " missing)
        return false
    }
    if (A_ScreenWidth != REF_W || A_ScreenHeight != REF_H) {
        ; the recorded rows are for 1920x1080: on other sizes one scroll moves the list another
        ; distance, so they would land on the wrong boxes (maybe GLASS CANNON) - don't guess
        missing := ""
        for name in targets
            if !done.Has(name)
                missing .= (missing = "" ? "" : ", ") name
        LogLine("modifiers: not found on this " A_ScreenWidth "x" A_ScreenHeight " screen: " missing)
        return false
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
        MoveTo(BTN.modScroll*)       ; move off the box so hover glow doesn't fool the check
        Sleep 450
    }
    Cap.Grab()
    return IsTicked(y)
}

; Scroll the modifier list: positive = down, negative = up.
ScrollMods(notches) {
    ActivateRoblox()
    MoveTo(BTN.modScroll[1] + 4, BTN.modScroll[2], 0)
    Sleep 60
    MoveTo(BTN.modScroll*)
    Sleep 120
    loop Abs(notches) {
        Send(notches > 0 ? "{WheelDown}" : "{WheelUp}")
        Sleep 320
    }
}

; Scroll the Roblox app's page down (AOTR's tile may be lower, e.g. in "Continue").
; The mouse sits over the middle of the page; hovering a tile there only shows ITS Play button.
AppScroll(notches := 5) {
    if DRY_RUN
        return
    ActivateRoblox()
    MoveTo(1000, 560, 0)
    Sleep 120
    loop notches {
        Send("{WheelDown}")
        Sleep 90
    }
    Sleep 900                              ; the page glides and loads its pictures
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
    dir := LOG_DIR
    try {
        DirCreate(dir)
        f := dir "\log.txt"
        if (FileExist(f) && FileGetSize(f) > 5000000)    ; ~5 MB, then it becomes log-old.txt
            FileMove(f, dir "\log-old.txt", true)
        if (IsSet(VSIM) && VSIM.t0)       ; --videosim: say where in the video it happened
            text := Format("[video {:5.2f} s] ", (A_TickCount - VSIM.t0) / 1000) text
        FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "." A_MSec "  " text "`n", f, "UTF-8")
    }
}

SaveSnapshot(tag) {
    dir := LOG_DIR                         ; debug\ (tests point it elsewhere)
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

; ---------------------------- PERK / ARTIFACT MENUS -------------------------
; Where the perk and artifact lists are in the lobby menu. Rejoin uses them to close a list
; it finds open (ListOpen + the close button) before it goes on to PLAY.
PERK_UI := {kind: "perk", title: "perks", menuY: 308
          , name: [1300, 285, 600, 85], button: [1395, 985, 350, 47], press: [1482, 1007]
          , limit: [1310, 232, 260, 50], close: [1851, 254]
          , cats: [[130, 213], [260, 213], [388, 213], [513, 213]], labels: ["Body", "Offence", "Defence", "Support"]
          , spots: [[625, 805], [645, 700], [1180, 830], [1327, 730]]}       ; perk slots around your character
ART_L := {kind: "art-left", title: "left artifacts", menuY: 370
          , name: [1385, 350, 490, 70], button: [1395, 885, 470, 45], press: [1472, 907]
          , limit: [1380, 312, 260, 46], close: [1852, 335]
          , cats: [[257, 213], [388, 213]], labels: ["Hat", "Glasses"]
          , rolls: [[1390, 515, 480, 45], [1390, 568, 480, 45]]               ; the two stat bars (rolls)
          , spots: [[721, 566]]}                                              ; left box next to your character

; Read the words in part of the screen (1920x1080 positions).
ReadText(x, y, w, h, grab := true) {
    if grab
        Cap.Grab()
    path := A_Temp "\aotr-farm-read.png"
    if !Cap.SaveCrop(path, x, y, w, h)
        return ""
    try return Trim(OcrFile(path))
    return ""
}

NameKey(s) => RegExReplace(StrUpper(s), "[^A-Z]")

; The game's own "TIME TAKEN 00:01:30" row on the results panel (raids; missions too if they show it),
; as "01:30". Reads the whole row so the label is checked too. "--:--" when it can't be read.
; Uses the last picture first (the still one the rewards were read from), then one fresh picture
; (fresh := false: only the last picture - for tests).
TimeTaken(fresh := true) {
    loop fresh ? 2 : 1 {
        txt := ReadText(700, 345 + RES_DY, 520, 50, A_Index > 1)
        if !InStr(NameKey(txt), "TIME")
            continue
        t := RegExReplace(txt, "[OoQD]", "0")
        if RegExMatch(t, "(\d{1,2})\s*[:.;]\s*(\d{2})\s*[:.;]\s*(\d{2})", &m) && m[2] < 60 && m[3] < 60
            return m[1] > 0 ? Format("{}:{:02}:{:02}", m[1] + 0, m[2], m[3]) : Format("{:02}:{:02}", m[2], m[3])
    }
    return "--:--"
}

; Same name? Allows one wrongly read letter on longer names.
SameName(a, b) {
    a := NameKey(a), b := NameKey(b)
    if (a = "" || b = "")
        return false
    if (a = b)
        return true
    return StrLen(a) >= 6 && Abs(StrLen(a) - StrLen(b)) <= 1 && EditDist(a, b) <= 1
}

EditDist(a, b) {
    prev := []
    loop StrLen(b) + 1
        prev.Push(A_Index - 1)
    loop parse a {
        i := A_Index, ca := A_LoopField
        cur := [i]
        loop parse b
            cur.Push(Min(prev[A_Index + 1] + 1, cur[A_Index] + 1, prev[A_Index] + (ca == A_LoopField ? 0 : 1)))
        prev := cur
    }
    return prev[prev.Length]
}

; The lobby menu's top bar (GEAR UP, QUESTS, EQUIPMENT, INVENTORY, MARKET ...) is on screen.
LobbyMenuShowing() {
    t := NameKey(ReadText(0, 50, 1400, 60))
    n := 0
    for w in ["QUESTS", "EQUIPMENT", "INVENTORY", "MARKET", "RANKINGS", "REGIMENT"]
        if InStr(t, w)
            n++
    return n >= 2
}
ListOpen(L) => InStr(NameKey(ReadText(L.limit*)), "LIMIT") || ListButton(L) != ""   ; LIMIT text, or an EQUIP / UNEQUIP button
ListButton(L) {
    t := StrUpper(ReadText(L.button*))
    return InStr(t, "UNEQUIP") ? "UNEQUIP" : InStr(t, "EQUIP") ? "EQUIP" : InStr(t, "ENHANCE") ? "ENHANCE" : ""
}

; ---- perk slots ----
; On the PERKS page every perk slot is a small icon floating in a slow circle around your character.
; Clicking one opens the list for that slot only: one category button on top (the Body slot has 4,
; and uses the first). A green tick = the perk in THIS slot. A perk that's in another slot shows
; only an ENHANCE button. Equipping puts the perk into the slot that was clicked.
; The icons keep moving, so the macro clicks spots around the circle until a slot opens.
PERK_RING := []
loop 30 {
    a := (A_Index - 1) * 12 * 3.14159265 / 180
    px := Round(978 + 387 * Cos(a)), py := Round(736 + 118 * Sin(a))   ; fitted to where the icons were in your video
    if !(px > 860 && px < 1090 && py < 790)     ; behind your character - can't be clicked there
        PERK_RING.Push([px, py])
}

; ---------------------------- TEXT READER -----------------------------------
; Reads words off a picture with the text reader built into Windows 10/11 (Windows.Media.Ocr,
; the same one the Snipping Tool uses). It only looks at a picture file - nothing touches Roblox.
; withLines: return each line it read with where it is ([{text, x, y, w, h}], in the picture's pixels).
OcrFile(path, withLines := false) {
    static engine := 0, decoderStatics := 0
    if !engine {
        ocrStatics := WinRTFactory("Windows.Media.Ocr.OcrEngine", "{5BFFA85A-3384-3540-9940-699120D428A8}")
        ComCall(10, ocrStatics, "ptr*", &engine := 0)                  ; TryCreateFromUserProfileLanguages
        ObjRelease(ocrStatics)
        if !engine
            throw Error("Windows text reader isn't available (no OCR language installed).")
        decoderStatics := WinRTFactory("Windows.Graphics.Imaging.BitmapDecoder", "{438CCB26-BCEF-4E95-BAD6-23A822E58D01}")
    }
    iid := Buffer(16)
    DllCall("ole32\CLSIDFromString", "WStr", "{905A0FE1-BC53-11DF-8C49-001E4FC686DA}", "Ptr", iid)   ; IRandomAccessStream
    DllCall("ShCore\CreateRandomAccessStreamOnFile", "WStr", path, "UInt", 0, "Ptr", iid, "Ptr*", &stream := 0, "HRESULT")
    ComCall(14, decoderStatics, "ptr", stream, "ptr*", &op := 0)       ; BitmapDecoder.CreateAsync(stream)
    decoder := WinRTWait(op)
    frame := ComObjQuery(decoder, "{FE287C9A-420C-4963-87AD-691436E08383}")   ; IBitmapFrameWithSoftwareBitmap
    ComCall(6, frame, "ptr*", &op := 0)                                 ; GetSoftwareBitmapAsync
    bmp := WinRTWait(op)
    ComCall(6, engine, "ptr", bmp, "ptr*", &op := 0)                    ; OcrEngine.RecognizeAsync(bitmap)
    result := WinRTWait(op)
    if withLines {
        out := withLines = "words" ? OcrWords(result) : OcrLines(result)
    } else {
        ComCall(8, result, "ptr*", &hText := 0)                         ; OcrResult.Text
        out := WinRTStr(hText)
    }
    for p in [result, bmp, decoder, stream]
        ObjRelease(p)
    frame := ""
    return out
}

; Every single word of an OcrResult, each with its own box: [{text, x, y, w, h}, ...]
OcrWords(result) {
    out := []
    rc := Buffer(16)
    ComCall(6, result, "ptr*", &lines := 0)                             ; OcrResult.Lines
    ComCall(7, lines, "uint*", &n := 0)
    loop n {
        ComCall(6, lines, "uint", A_Index - 1, "ptr*", &tl := 0)
        ComCall(6, tl, "ptr*", &words := 0)                             ; OcrLine.Words
        ComCall(7, words, "uint*", &wn := 0)
        loop wn {
            ComCall(6, words, "uint", A_Index - 1, "ptr*", &wd := 0)
            ComCall(6, wd, "ptr", rc)                                   ; OcrWord.BoundingRect
            ComCall(7, wd, "ptr*", &hText := 0)                         ; OcrWord.Text
            out.Push({text: WinRTStr(hText), x: NumGet(rc, 0, "Float"), y: NumGet(rc, 4, "Float")
                , w: NumGet(rc, 8, "Float"), h: NumGet(rc, 12, "Float")})
            ObjRelease(wd)
        }
        ObjRelease(words), ObjRelease(tl)
    }
    ObjRelease(lines)
    return out
}

; The lines of an OcrResult, each with the box around its words.
OcrLines(result) {
    out := []
    rc := Buffer(16)
    ComCall(6, result, "ptr*", &lines := 0)                             ; OcrResult.Lines
    ComCall(7, lines, "uint*", &n := 0)                                 ; .Size
    loop n {
        ComCall(6, lines, "uint", A_Index - 1, "ptr*", &tl := 0)        ; .GetAt(i)
        ComCall(7, tl, "ptr*", &hText := 0)                             ; OcrLine.Text
        txt := WinRTStr(hText)
        ComCall(6, tl, "ptr*", &words := 0)                             ; OcrLine.Words
        ComCall(7, words, "uint*", &wn := 0)
        x1 := 99999, y1 := 99999, x2 := -99999, y2 := -99999
        loop wn {
            ComCall(6, words, "uint", A_Index - 1, "ptr*", &wd := 0)
            ComCall(6, wd, "ptr", rc)                                   ; OcrWord.BoundingRect
            x := NumGet(rc, 0, "Float"), y := NumGet(rc, 4, "Float")
            x1 := Min(x1, x), y1 := Min(y1, y)
            x2 := Max(x2, x + NumGet(rc, 8, "Float")), y2 := Max(y2, y + NumGet(rc, 12, "Float"))
            ObjRelease(wd)
        }
        ObjRelease(words), ObjRelease(tl)
        if wn
            out.Push({text: txt, x: x1, y: y1, w: x2 - x1, h: y2 - y1})
    }
    ObjRelease(lines)
    return out
}

WinRTStr(h) {
    s := StrGet(DllCall("combase\WindowsGetStringRawBuffer", "Ptr", h, "UInt*", &len := 0, "Ptr"), "UTF-16")
    DllCall("combase\WindowsDeleteString", "Ptr", h)
    return s
}

WinRTFactory(className, iidStr) {
    DllCall("combase\WindowsCreateString", "WStr", className, "UInt", StrLen(className), "Ptr*", &hs := 0)
    iid := Buffer(16)
    DllCall("ole32\CLSIDFromString", "WStr", iidStr, "Ptr", iid)
    DllCall("combase\RoGetActivationFactory", "Ptr", hs, "Ptr", iid, "Ptr*", &factory := 0, "HRESULT")
    DllCall("combase\WindowsDeleteString", "Ptr", hs)
    return factory
}

; Wait for a Windows async call to finish, then return its result.
WinRTWait(op) {
    info := ComObjQuery(op, "{00000036-0000-0000-C000-000000000046}")  ; IAsyncInfo
    t0 := A_TickCount
    loop {
        ComCall(7, info, "uint*", &status := 0)                         ; Status: 0 running, 1 done
        if (status != 0)
            break
        if (A_TickCount - t0 > 10000)
            throw Error("Text reader timed out.")
        Sleep 5
    }
    if (status != 1)
        throw Error("Text reader failed (status " status ").")
    ComCall(8, op, "ptr*", &res := 0)                                   ; GetResults
    ObjRelease(op)
    return res
}

; ---------------------------- REWARDS ---------------------------------------
; After every game the macro looks at the OBTAINED row on the results screen and adds what
; dropped to running totals (from when you press Start): Gold, Gems, Scrolls, Epic / Legendary /
; Mythical perks, Serums, Fragments, Masks, Parchments, Slimes.
;  - Which reward: its icon is matched against icons taken from your results screens.
;  - How many: the number under the icon, read with Windows' text reader (made big and dark first).
;    Items with no readable number count as 1 (single drops show a tiny "1").
; Icons it doesn't know are saved in debug\rewards so they can be added.
; Names from your Outskirts drop table. Perk stars: purple = Epic, gold = Legendary, red = Mythical.
REWARD_GROUPS := Map("GOLD", "Gold", "GEMS", "Gems", "SCROLL", "Scrolls"
                   , "PERK_EPIC", "Epic perks", "PERK_LEGENDARY", "Legendary perks", "PERK_MYTHICAL", "Mythical perks"
                   , "SERUM", "Serums", "MASK", "Masks", "PARCHMENT", "Parchments", "SLIME", "Slimes"
                   , "FRAG_BODY", "Body fragments", "FRAG_DEFENSE", "Defense fragments"
                   , "FRAG_SUPPORT", "Support fragments", "FRAG_OFFENSE", "Offense fragments"
                   ; Female Titan raid (FREEDOM) - names from the raid's DROPS list. "Random ... Perk"
                   ; and "Random Divine Fragment" show up as the real perk / fragment, so they count there.
                   , "RAID_RING", "Rings", "RAID_SURGE", "Fractured Surge", "RAID_ATTIRE", "Annie's Attire"
                   , "RAID_PONCHO", "Rain Ponchos", "RAID_LIGHTNING", "Blue Lightning", "RAID_HOODIE", "Hoodies"
                   , "RAID_SHARD", "Female Shards", "RAID_VEIL", "Blazing Veil", "RAID_KEY", "Keys"
                   , "RAID_SERUM", "Female Serums", "RAID_SCARS", "Female Scars", "RAID_NECKLACE", "Crystal Necklaces"
                   , "RAID_VESSEL", "Mythic Vessels", "RAID_V_VOID", "Void's Call", "RAID_V_BRUTE", "Brute Force"
                   , "RAID_V_PUGILIST", "Pugilist", "RAID_V_NOXIOUS", "Noxious Blood"
                   , "RAID_V_THUNDER", "Thunderous Attunement", "RAID_BLOSSOM", "Scarlet Blossoms", "RAID_COUNTER", "Counter Guard"
                   ; Colossal Titan raid (ABERRANT).
                   , "COL_SCARS", "Colossal Scars", "COL_SERUM", "Colossal Serums", "COL_CLOAK", "Scorched Cloaks"
                   , "COL_BOMB", "Atomic Bombs", "COL_SHARD", "Colossal Shards", "COL_SWEATER", "Sweaters"
                   , "COL_ATTIRE", "Warrior's Attire", "COL_MASK", "Sleeping Masks"
                   , "COL_MUSHROOM", "Mushroom Clouds", "COL_EXPLOSION", "Superheated", "COL_RAREPERK", "Rare perks")
REWARD_ORDER := ["Gold", "Gems", "Scrolls", "Epic perks", "Legendary perks", "Mythical perks", "Serums"
               , "Body fragments", "Defense fragments", "Support fragments", "Offense fragments"
               , "Masks", "Parchments", "Slimes"]
; what a raid can drop, in the order the box / Discord list it (only these are shown in raid mode)
RAID_ORDER := ["Gold", "Rings", "Fractured Surge", "Annie's Attire", "Rain Ponchos", "Blue Lightning", "Hoodies"
             , "Female Shards", "Blazing Veil", "Keys", "Epic perks", "Legendary perks", "Mythical perks", "Counter Guard"
             , "Female Serums", "Female Scars", "Crystal Necklaces", "Void's Call", "Brute Force", "Pugilist", "Noxious Blood", "Thunderous Attunement"
             , "Mythic Vessels", "Scarlet Blossoms"
             , "Body fragments", "Defense fragments", "Support fragments", "Offense fragments", "Gems"]
COLOSSAL_ORDER := ["Gold", "Sleeping Masks", "Warrior's Attire", "Sweaters", "Colossal Shards", "Atomic Bombs"
             , "Mushroom Clouds", "Superheated", "Keys", "Rare perks", "Epic perks", "Legendary perks", "Mythical perks"
             , "Colossal Scars", "Scorched Cloaks", "Colossal Serums"
             , "Counter Guard", "Void's Call", "Brute Force", "Pugilist", "Noxious Blood", "Thunderous Attunement", "Mythic Vessels"
             , "Body fragments", "Defense fragments", "Support fragments", "Offense fragments", "Gems"]
; short name and dot colour of each reward (the small box and the Home page)
REWARD_LOOK := Map("Gold", ["Gold", "F0C75E"], "Gems", ["Gems", "5AB8F0"], "Scrolls", ["Scrolls", "D9B98C"]
    , "Epic perks", ["Epic perks", "A77BF3"], "Legendary perks", ["Legendary perks", "F59E3A"]
    , "Mythical perks", ["Mythical perks", "E5604D"], "Serums", ["Serums", "6FCF7F"]
    , "Body fragments", ["Body frags", "E58A8A"], "Defense fragments", ["Defense frags", "6FA8E8"]
    , "Support fragments", ["Support frags", "7FD1A8"], "Offense fragments", ["Offense frags", "E89A5E"]
    , "Masks", ["Masks", "C8CDD4"], "Parchments", ["Parchments", "D6C7A1"], "Slimes", ["Slimes", "8FD45E"]
    , "Rings", ["Rings", "B58CF5"], "Fractured Surge", ["Fractured Surge", "E8B44F"]
    , "Annie's Attire", ["Annie's Attire", "9C7BD8"], "Rain Ponchos", ["Rain Ponchos", "8A6FC4"]
    , "Blue Lightning", ["Blue Lightning", "7FA8F5"], "Hoodies", ["Hoodies", "E9DDB8"]
    , "Female Shards", ["Female Shards", "D9A85A"], "Blazing Veil", ["Blazing Veil", "6FA8E8"], "Keys", ["Keys", "C9A2F7"]
    , "Female Serums", ["Female Serums", "E5604D"], "Female Scars", ["Female Scars", "D9534F"]
    , "Crystal Necklaces", ["Necklaces", "EDA3A3"], "Mythic Vessels", ["Other vessels", "F07A4A"]
    , "Void's Call", ["Void's Call", "8E6CF0"], "Brute Force", ["Brute Force", "E8A65A"]
    , "Pugilist", ["Pugilist", "5FD3D0"], "Noxious Blood", ["Noxious Blood", "D9534F"]
    , "Thunderous Attunement", ["Thunderous", "F2D14A"]
    , "Scarlet Blossoms", ["Scarlet Blossoms", "F28DD7"], "Counter Guard", ["Counter Guard", "E9C46A"]
    , "Colossal Scars", ["Colossal Scars", "D9534F"], "Colossal Serums", ["Colossal Serums", "E5604D"]
    , "Scorched Cloaks", ["Scorched Cloaks", "C8553D"], "Atomic Bombs", ["Atomic Bombs", "E8B44F"]
    , "Colossal Shards", ["Colossal Shards", "D9A85A"], "Sweaters", ["Sweaters", "C9965A"]
    , "Warrior's Attire", ["Warrior's Attire", "9C7BD8"], "Sleeping Masks", ["Sleeping Masks", "8A6FC4"]
    , "Mushroom Clouds", ["Mushroom Clouds", "7FA8F5"], "Superheated", ["Superheated", "6FA8E8"], "Rare perks", ["Rare perks", "5AA9E6"])

; How the raid rewards are grouped in the Discord message: [group, [[reward, short name], ...]]
RAID_GROUPS := [["Perks", []]
    , ["Vessels", [["Counter Guard", "Counter Guard"], ["Void's Call", "Void's Call"], ["Brute Force", "Brute Force"]
        , ["Pugilist", "Pugilist"], ["Noxious Blood", "Noxious Blood"]
        , ["Thunderous Attunement", "Thunderous Attunement"], ["Scarlet Blossoms", "Blossoms"], ["Mythic Vessels", "Other vessel"]]]
    , ["Cosmetics", [["Annie's Attire", "Attire"], ["Rain Ponchos", "Ponchos"], ["Fractured Surge", "Fractured Surge"]
        , ["Blue Lightning", "Blue Lightning"], ["Blazing Veil", "Blazing Veil"]]]
    , ["Artifacts", [["Rings", "Rings"], ["Hoodies", "Hoodies"], ["Crystal Necklaces", "Necklaces"], ["Female Scars", "Scars"]]]
    , ["Fragments", [["Body fragments", "Body"], ["Defense fragments", "Defense"], ["Support fragments", "Support"]
        , ["Offense fragments", "Offense"]]]
    , ["Other", [["Female Shards", "Shards"], ["Keys", "Keys"], ["Female Serums", "Serums"], ["Gems", "Gems"]]]]
COLOSSAL_GROUPS := [["Perks", []]
    , ["Vessels", [["Counter Guard", "Counter Guard"], ["Void's Call", "Void's Call"], ["Brute Force", "Brute Force"]
        , ["Pugilist", "Pugilist"], ["Noxious Blood", "Noxious Blood"]
        , ["Thunderous Attunement", "Thunderous Attunement"], ["Mythic Vessels", "Other vessel"]]]
    , ["Cosmetics", [["Warrior's Attire", "Attire"], ["Mushroom Clouds", "Mushroom Clouds"], ["Superheated", "Superheated"]]]
    , ["Artifacts", [["Sleeping Masks", "Sleeping Masks"], ["Sweaters", "Sweaters"], ["Scorched Cloaks", "Scorched Cloaks"]
        , ["Atomic Bombs", "Atomic Bombs"], ["Colossal Scars", "Scars"]]]
    , ["Fragments", [["Body fragments", "Body"], ["Defense fragments", "Defense"], ["Support fragments", "Support"]
        , ["Offense fragments", "Offense"]]]
    , ["Other", [["Colossal Shards", "Shards"], ["Keys", "Keys"], ["Colossal Serums", "Serums"], ["Gems", "Gems"]]]]

; The list shown for the mode being farmed (and the one always shown even at 0)
IsColossal() => IsRaid() && RaidSet().key = "Colossal"
RaidOrder() => IsColossal() ? COLOSSAL_ORDER : RAID_ORDER
RaidGroups() => IsColossal() ? COLOSSAL_GROUPS : RAID_GROUPS
RewardOrder() => IsRaid() ? RaidOrder() : REWARD_ORDER
RewardAlways(grp) => grp = "Gold" || (grp = "Gems" && !IsRaid())

RewardSigs() {
    static sigs := ""
    if IsObject(sigs)
        return sigs
    sigs := []
    for t in REWARD_SIGS {
        cells := []
        for c in StrSplit(t[2], ";") {
            v := StrSplit(c, ",")
            cells.Push([Integer(v[1]), Integer(v[2]), Integer(v[3])])
        }
        sigs.Push({name: t[1], cells: cells})
    }
    return sigs
}

; Left x of every reward box in a row (boxes are centred, so the spots move with how many
; there are) - found by the gold frame along their top edge. Uses the last screen grab.
RewardBoxes(y) {
    out := []
    start := 0, last := 0, gap := 0
    x := 570
    while (x <= 1350) {
        hit := false
        for dy in [-1, 0, 1, 2] {
            c := Cap.Pixel(x, y + dy)
            r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            if ((r > 130 && g > 100 && r - b > 40) || Max(r, g, b) > 150) {    ; gold, pale gold or a bright rarity colour
                hit := true
                break
            }
        }
        if hit {
            if !start
                start := x
            last := x, gap := 0
        } else if start {
            gap++
            if (gap > 3) {
                if (last - start >= 45)
                    out.Push(start)
                start := 0
            }
        }
        x++
    }
    if (start && last - start >= 45)
        out.Push(start)
    return out
}

; The exact height of the reward boxes' top edge near y0. The reading needs it to the pixel (2 px
; off and every number comes out wrong), and the panel doesn't always settle on the same spot.
; The edge = a row of frame colour with dark panel just above it. Gives y0 back if none is found.
RewardRowY(y0) {
    counts := Map(), best := 0, bestY := y0
    y := y0 - 12
    while (y <= y0 + 12) {
        n := 0, x := 575
        while (x <= 1345) {
            c := Cap.Pixel(x, y), u := Cap.Pixel(x, y - 4)
            r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            if (((r > 130 && g > 100 && r - b > 40) || Max(r, g, b) > 150)
                && ((u >> 16) & 0xFF) + ((u >> 8) & 0xFF) + (u & 0xFF) < 200)
                n++
            x += 3
        }
        counts[y] := n
        if (n > best)
            best := n, bestY := y
        y++
    }
    if (best < 15 || counts[y0] >= best * 0.6)
        return y0                         ; the usual height is on the edge: keep it
    y := bestY                            ; the edge is ~2 px thick: take its first row
    while (counts.Has(y - 1) && counts[y - 1] >= best * 0.6)
        y--
    return y
}

; Which reward is this? Compares an 8x6 colour grid of the icon with the known ones.
RewardKind(x, y) {
    if IsRaid()
        return RaidRewardKind(x, y)      ; raids: only the raid's own drops (+ Gold, EXP, perks, fragments)
    if RewardStripRainbow(x, y)
        return FragmentKind(x, y)        ; fragments: rainbow strip, sorted by crystal colour
    best := "OTHER", bestD := 1e9
    cells := IconGrid(x, y)
    for s in RewardSigs() {
        d := 0
        for idx, c in cells
            d += Abs(c[1] - s.cells[idx][1]) + Abs(c[2] - s.cells[idx][2]) + Abs(c[3] - s.cells[idx][3])
        d /= cells.Length * 3
        if (d < bestD)
            bestD := d, best := s.name
    }
    if (bestD > 9)
        return "OTHER"
    ; the Mask (blue strip) looks like the Serum (red strip)
    red := RewardStripRed(x, y)
    if (best = "MASK" || best = "SERUM")
        best := red ? "SERUM" : "MASK"
    else if (best = "FRAGMENT" || best = "GREEN FRAGMENT")
        best := red ? "PERK_MYTHICAL" : FragmentKind(x, y)
    return best
}

; The 8x6 colour grid of the icon in the reward box at (x, y).
IconGrid(x, y) {
    cells := []
    loop 6 {
        j := A_Index - 1
        loop 8 {
            i := A_Index - 1
            sr := 0, sg := 0, sb := 0, n := 0
            yy := y + 4 + j * 6
            while (yy < y + 10 + j * 6) {
                xx := x + 6 + i * 7
                while (xx < x + 13 + i * 7) {
                    c := Cap.Pixel(xx, yy)
                    sr += (c >> 16) & 0xFF, sg += (c >> 8) & 0xFF, sb += c & 0xFF, n++
                    xx += 2
                }
                yy += 2
            }
            cells.Push([sr / n, sg / n, sb / n])
        }
    }
    return cells
}

; Raid rewards. Each icon must also have the right rarity (the coloured strip along the bottom
; of the box), so a raid item can never be taken for an Outskirts one or the other way round.
RaidRewardKind(x, y) {
    rar := StripRarity(x, y)
    cells := IconGrid(x, y)
    best := "OTHER", bestD := 1e9
    for s in RaidSigs() {
        if (s.rar != "" && s.rar != rar)
            continue
        if (s.rar = "" && rar = "red")    ; EXP, Gold, Gems are never in a red box (a cyan vessel once read as EXP)
            continue
        d := 0
        for idx, c in cells
            d += Abs(c[1] - s.cells[idx][1]) + Abs(c[2] - s.cells[idx][2]) + Abs(c[3] - s.cells[idx][3])
        d /= cells.Length * 3
        if (d < bestD)
            bestD := d, best := s.name
    }
    ; every Mythic Vessel has its own icon (Pugilist, Brute Force, Void's Call, Thunderous Attunement,
    ; Noxious Blood ...), and the other red drops are all known - so a red one it doesn't know is a vessel
    if (bestD > 10)
        return rar = "red" ? "RAID_VESSEL" : "OTHER"
    ; a named vessel (Void's Call, Brute Force, Pugilist, Noxious Blood, Thunderous) must match closely; a red icon
    ; that is only roughly like one is another vessel - counted as "Other vessel", its picture saved
    if (SubStr(best, 1, 7) = "RAID_V_")
        return bestD <= 5 ? best : "RAID_VESSEL"   ; (a blurry resized copy read 3.6-4.2, other icons 11+)
    if (rar = "red" && best != "RAID_VESSEL") {
        ; dark red-box icons all look alike in colour (Void's Call once read as a Crystal Necklace at 6.1).
        ; A Mythical perk must have the perk STAR shape (real ones 0.04-0.05, vessels 0.09+), and the
        ; other red drops must match closely (real ones 0.2-1.4) - anything else is a vessel.
        if (best = "PERK_MYTHICAL" ? StarShape(cells) > 0.07 : bestD > (SubStr(best, 1, 4) = "COL_" ? 4.5 : 3.5))
            return "RAID_VESSEL"
    }
    if (best = "FRAGMENT" || best = "GREEN FRAGMENT")
        return FragmentKind(x, y)
    return best
}

; How far an icon's light-and-dark pattern is from the perk star (0 = the same shape, any colour).
StarShape(cells) {
    static stars := ""
    if !IsObject(stars) {
        stars := []
        for t in REWARD_SIGS
            if (t[1] = "PERK_EPIC" || t[1] = "PERK_LEGENDARY" || t[1] = "PERK_MYTHICAL")
                stars.Push(ShapeOf(SigCells(t[2])))
    }
    mine := ShapeOf(cells), best := 1
    for st in stars {
        d := 0
        for i, v in mine
            d += Abs(v - st[i])
        best := Min(best, d / mine.Length)
    }
    return best
}

; Each cell's brightness (its brightest colour), stretched to 0..1.
ShapeOf(cells) {
    v := [], lo := 255, hi := 0
    for c in cells {
        m := Max(c[1], c[2], c[3])
        v.Push(m), lo := Min(lo, m), hi := Max(hi, m)
    }
    for i, m in v
        v[i] := (m - lo) / Max(hi - lo, 1)
    return v
}

; Raid icons: RAID_SIGS + the ones shared with missions (EXP, Gold, Gems, perks, fragments).
; Colossal: COLOSSAL_SIGS + the Keys and vessels from RAID_SIGS (they drop in both raids).
RaidSigs() {
    static cache := Map()
    col := IsColossal()
    if cache.Has(col)
        return cache[col]
    sigs := cache[col] := []
    shared := Map("EXP", "", "BLUE EXP", "", "GOLD", "", "GEMS", "", "PERK_EPIC", "purple"
                , "PERK_LEGENDARY", "gold", "PERK_MYTHICAL", "red", "FRAGMENT", "rainbow", "GREEN FRAGMENT", "rainbow")
    for t in RAID_SIGS
        if (!col || t[1] = "RAID_KEY" || t[1] = "RAID_VESSEL" || SubStr(t[1], 1, 7) = "RAID_V_")
            sigs.Push({name: t[1], rar: t[2], cells: SigCells(t[3])})
    if col
        for t in COLOSSAL_SIGS
            sigs.Push({name: t[1], rar: t[2], cells: SigCells(t[3])})
    for t in REWARD_SIGS
        if shared.Has(t[1])
            sigs.Push({name: t[1], rar: shared[t[1]], cells: SigCells(t[2])})
    return sigs
}

SigCells(txt) {
    cells := []
    for c in StrSplit(txt, ";") {
        v := StrSplit(c, ",")
        cells.Push([Integer(v[1]), Integer(v[2]), Integer(v[3])])
    }
    return cells
}

; Rarity of a reward box from its bottom strip: grey, green, blue, purple, gold, red or rainbow.
StripRarity(x, y) {
    l := StripColour(x + 8, x + 20, y), rr := StripColour(x + 52, x + 64, y)
    if (l[3] > 140 && rr[3] > 140 && l[1] - rr[1] > 40)
        return "rainbow"
    r := (l[1] + rr[1]) / 2, g := (l[2] + rr[2]) / 2, b := (l[3] + rr[3]) / 2
    if (r > 120 && r - g > 70 && r - b > 90)       ; red (the gold frame line under it can tint it orange)
        return "red"
    if (r > 140 && g > 100 && b < 90)
        return "gold"
    if (g > 140 && r < 120 && b < 120)
        return "green"
    if (b > 130 && r > 100 && g < 110)
        return "purple"
    if (b > 130 && r < 100)
        return "blue"
    return "grey"
}

; Is the coloured strip along the bottom of the box red (Mythical rarity)?
RewardStripRed(x, y) {
    sr := 0, sg := 0, sb := 0, n := 0
    for yy in [y + 67, y + 68, y + 69] {
        xx := x + 8
        while (xx < x + 64) {
            c := Cap.Pixel(xx, yy)
            sr += (c >> 16) & 0xFF, sg += (c >> 8) & 0xFF, sb += c & 0xFF, n++
            xx += 4
        }
    }
    return sr / n > 120 && sg / n < 70 && sb / n < 70
}

; The number under a reward (like 541,475), or -1 if it can't be read.
RewardAmount(x, y) {
    path := A_Temp "\aotr-farm-amount.png"
    for pass in [[3, 40], [5, 50]] {               ; two clean-ups: 3x bigger, then 5x with a stronger cut
        if !Cap.SaveCropForText(path, x + 4, y + 44, 68, 24, pass[1], pass[2])
            return -1
        try t := OcrFile(path)
        catch
            return -1
        t := StrReplace(StrReplace(StrReplace(StrReplace(t, "O", "0"), "o", "0"), "I", "1"), "l", "1")
        t := RegExReplace(StrReplace(t, ".", ","), "[^0-9,]")
        if RegExMatch(t, "^\d{1,3}(,\d{3})*$")
            return Integer(StrReplace(t, ","))
    }
    return -1
}

; The rewards on the results screen right now: [{kind, amount}, ...]. Uses the last grab.
RewardsOnScreen(saveUnknown := true, readAmounts := true) {
    got := []
    ry := RewardRowY(625 + RES_DY)        ; the row's real height (the panel can settle a few px off)
    for y in [ry, ry + 82] {
        for x in RewardBoxes(y) {
            if !IsRewardBox(x, y)        ; (a red screen behind a half-drawn panel once read as 3 vessels)
                continue
            kind := RewardKind(x, y)
            maxd := kind = "GOLD" ? 7 : kind = "GEMS" ? 4 : 2
            amount := (readAmounts && kind != "EXP" && kind != "BLUE EXP" && kind != "PUMPKINS") ? RewardNumber(x, y, maxd) : -1
            got.Push({kind: kind, amount: amount})
            if ((kind = "OTHER" || kind = "RAID_VESSEL") && saveUnknown)   ; (a vessel without a name yet too)
                SaveRewardIcon(x, y)
        }
    }
    return got
}

; ---- reading the numbers under rewards ----
; The numbers are tiny (about 10 px tall), so instead of the text reader the macro lines up
; digit stencils (learned from your overnight results) from the right edge of the number and
; keeps the best-fitting sequence. Commas sit every 3 digits. 148 of 150 numbers read exactly
; right when tested on pictures it hadn't learned from.
DigitStencils() {
    static st := ""
    if IsObject(st)
        return st
    st := Map()
    for d, w in DIGIT_W {
        vals := []
        for v in StrSplit(DIGIT_T[d], ",")
            vals.Push(v + 0)
        st[d] := {w: w, t: vals}
    }
    return st
}

; Read the number under the reward box at (x, y). maxDigits limits the search. -1 = no number.
RewardNumber(x, y, maxDigits := 9) {
    static H := 17, AW := 70
    st := DigitStencils()
    ; the number area: 0 = background .. 1 = text
    A := []
    A.Capacity := H * AW
    colInk := []
    loop AW
        colInk.Push(0)
    loop H {
        j := A_Index - 1
        loop AW {
            c := Cap.Pixel(x + 2 + A_Index - 1, y + 50 + j)
            m := Min((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF)
            v := Max(0, Min(1, (m - 60) / 150))
            A.Push(v)
            if (v > colInk[A_Index])
                colInk[A_Index] := v
        }
    }
    first := 0, last := 0
    for i, v in colInk
        if (v > 0.35) {
            if !first
                first := i
            last := i
        }
    if !last
        return -1
    ; text left of each column (to see if a reading has used all of it)
    inkBefore := [0]
    for i, v in colInk {
        s := 0
        loop H
            s += A[(A_Index - 1) * AW + i]
        inkBefore.Push(inkBefore[i] + s)
    }
    ; how well each stencil fits with its left edge at each column (worked out once)
    fit := Map()
    for d, s in st {
        arr := []
        x0 := 0
        while (x0 + s.w <= AW) {
            e := 0
            loop H {
                r := A_Index - 1
                loop s.w
                    e += Abs(A[r * AW + x0 + A_Index] - s.t[r * s.w + A_Index])
            }
            arr.Push(e / H)              ; = mean mismatch * width
            x0++
        }
        fit[d] := arr
    }
    ; grow readings from the right, keeping the best 20 each step
    right := last + 1                    ; 0-based column just after the text
    beams := [[0.0, right, ""]]
    best := "", bestCost := 1e18
    loop maxDigits {
        n := A_Index
        nb := []
        for b in beams {
            cost := b[1], xx := b[2], s := b[3]
            if (n > 1 && Mod(n - 1, 3) = 0) {                   ; a comma goes here
                wc := st[","].w
                if (xx - wc < 0)
                    continue
                cost += fit[","][xx - wc + 1], xx -= wc, s := "," s
            }
            for d in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"] {
                wd := st[d].w
                for jit in [-1, 0, 1] {
                    x1 := xx + jit, x0 := x1 - wd
                    if (x0 < 0 || x1 > AW || x1 <= first - 1)   ; no digits where there's no text
                        continue
                    nb.Push([cost + fit[d][x0 + 1], x0, d s])
                }
            }
        }
        beams := Cheapest(nb, 20)
        for b in beams {
            total := b[1] + inkBefore[Max(1, b[2])] * 0.5        ; text left over = not finished
            if (total < bestCost)
                bestCost := total, best := b[3]
        }
    }
    return best = "" ? -1 : Integer(StrReplace(best, ","))
}

; The n cheapest entries of [[cost, ...], ...]
Cheapest(list, n) {
    out := []
    for item in list {
        if (out.Length < n || item[1] < out[out.Length][1]) {
            i := out.Length
            while (i >= 1 && out[i][1] > item[1])
                i--
            out.InsertAt(i + 1, item)
            if (out.Length > n)
                out.Pop()
        }
    }
    return out
}

; Fragments have a rainbow strip (pink on the left, blue on the right) along the bottom of the box.
RewardStripRainbow(x, y) {
    l := StripColour(x + 8, x + 20, y), r := StripColour(x + 52, x + 64, y)
    return l[3] > 140 && r[3] > 140 && l[1] - r[1] > 40
}

StripColour(x0, x1, y) {
    sr := 0, sg := 0, sb := 0, n := 0
    for yy in [y + 67, y + 68, y + 69] {
        xx := x0
        while (xx < x1) {
            c := Cap.Pixel(xx, yy)
            sr += (c >> 16) & 0xFF, sg += (c >> 8) & 0xFF, sb += c & 0xFF, n++
            xx += 2
        }
    }
    return [sr / n, sg / n, sb / n]
}

; Which fragment, by the colour of its crystal: yellow Body, blue Defense, green Support, red Offense.
FragmentKind(x, y) {
    sr := 0, sg := 0, sb := 0, n := 0
    yy := y + 8
    while (yy < y + 45) {
        xx := x + 10
        while (xx < x + 62) {
            c := Cap.Pixel(xx, yy)
            r := (c >> 16) & 0xFF, g := (c >> 8) & 0xFF, b := c & 0xFF
            if (Max(r, g, b) > 120)
                sr += r, sg += g, sb += b, n++
            xx += 2
        }
        yy += 2
    }
    if !n
        return "FRAG_OFFENSE"
    r := sr / n, g := sg / n, b := sb / n
    if (g > r + 40 && g > b + 30)
        return "FRAG_SUPPORT"
    if (b > r + 40 && b >= g)
        return "FRAG_DEFENSE"
    if (r > g + 50 && r > b + 50)
        return "FRAG_OFFENSE"
    return "FRAG_BODY"
}

; Add this game's rewards to the totals (uses the results screen the macro just looked at).
TallyRewards() {
    ; Read the row again and again until two reads in a row say exactly the same (items AND
    ; amounts). A panel still sliding in gives different numbers each time (367,125 once read as
    ; 192,125), so only a reading that holds still is counted. Up to ~3 s.
    rows := "", prev := "", same := false
    loop 10 {
        if (A_Index > 1) {
            Sleep 300
            if !Detect().results          ; (also keeps RES_DY right if HEAL pushed the panel up)
                break
        }
        rows := RewardsOnScreen(false)
        key := ""
        for r in rows
            key .= r.kind "=" r.amount ";"
        if (key = prev) {
            same := true
            break
        }
        prev := key
    }
    if !same
        LogLine("rewards: the reward row kept changing - counting the last reading")
    try {                                 ; picture of the reward row (last 20 games), to check the counting
        DirCreate(A_ScriptDir "\debug\rewards")
        Cap.SaveCrop(A_ScriptDir "\debug\rewards\game-" Format("{:02}", Mod(G.missions, 20) + 1) ".png", 575, 600 + RES_DY, 780, 190)
    }
    line := ""
    for r in RewardsOnScreen() {          ; the settled picture again (also keeps pictures of unknown icons)
        if (r.kind = "OTHER") {
            G.rewOther++
            line .= (line = "" ? "" : ", ") "unknown item"
            continue
        }
        if !REWARD_GROUPS.Has(r.kind)
            continue                      ; EXP, pumpkins ... aren't counted
        grp := REWARD_GROUPS[r.kind]
        amt := r.amount
        if (grp = "Gold" || grp = "Gems") {
            ; big numbers: only counted if the reading is believable for one game, never guessed
            lo := grp = "Gold" ? 100000 : 10, hi := grp = "Gold" ? 3000000 : 2000
            G.rewSeen[grp] += 1
            ; (no "close to the usual amount" rule any more: a few early misreads became the
            ; "usual" and then every correct reading was thrown away. Two matching reads instead.)
            if (amt < lo || amt > hi) {
                G.rewUnread++
                line .= (line = "" ? "" : ", ") grp " (couldn't read)"
                continue
            }
            G.rewRead[grp] += 1
            G.rewVals[grp].Push(amt)
            if (G.rewVals[grp].Length > 40)
                G.rewVals[grp].RemoveAt(1)
        } else if (amt < 1 || amt > 50) {
            amt := 1                      ; single drops show a tiny 1
        }
        G.rew[grp] += amt
        line .= (line = "" ? "" : ", ") grp " +" amt
    }
    G.lastDrops := line
    LogLine("rewards game " G.missions + 1 ": " (line = "" ? "none" : line))
}

; A real reward box is dark inside: its top corners are panel colour (real boxes 73 at most, R+G+B).
; Game 89 on 2026-11-20 read a plain orange-red screen (about 194) as three red "vessel" boxes.
IsRewardBox(x, y) {
    for cx in [x + 8, x + 65] {
        s := 0
        loop 3 {
            yy := y + 7 + A_Index
            loop 3 {
                c := Cap.Pixel(cx + A_Index - 1, yy)
                s += ((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF)
            }
        }
        if (s / 9 > 150)
            return false
    }
    return true
}

; Keep a picture of an icon it doesn't know (debug\rewards), so it can be added later.
SaveRewardIcon(x, y, prefix := "unknown-") {
    try {
        DirCreate(A_ScriptDir "\debug\rewards")
        Cap.SaveCrop(A_ScriptDir "\debug\rewards\" prefix A_Now "-" x ".png", x, y, 74, 74)
    }
}

Median(arr) {
    if !arr.Length
        return 0
    v := arr.Clone()
    loop v.Length - 1 {                   ; small list - simple sort
        i := A_Index
        loop v.Length - i
            if (v[A_Index] > v[A_Index + 1]) {
                t := v[A_Index], v[A_Index] := v[A_Index + 1], v[A_Index + 1] := t
            }
    }
    return v[(v.Length + 1) // 2]
}

; "1.25M", "541K", "980"
Short(n) {
    if (n >= 1000000000)
        return Format("{:.2f}B", n / 1000000000)
    if (n >= 1000000)
        return Format("{:.2f}M", n / 1000000)
    if (n >= 10000)
        return Format("{:.0f}K", n / 1000)
    return n
}

; Totals since Start, for the box, the panel and Discord.
RewardsText(long := false) {
    out := ""
    for grp in RewardOrder() {
        if (!long && !RewardAlways(grp) && !G.rew[grp])
            continue                      ; the box only lists what has dropped
        val := long ? G.rew[grp] : Short(G.rew[grp])
        ; Gold / Gems: when some games' numbers couldn't be read, add those games at the
        ; average of the ones that were read, and say so ("~" = estimate)
        if (G.rewSeen.Has(grp) && G.rewSeen[grp] > G.rewRead[grp] && G.rewRead[grp] > 0) {
            est := Round(G.rew[grp] + G.rew[grp] / G.rewRead[grp] * (G.rewSeen[grp] - G.rewRead[grp]))
            val := long ? "~" est " (read " G.rewRead[grp] " of " G.rewSeen[grp] " games, the rest estimated)" : "~" Short(est)
        }
        out .= (out = "" ? "" : long ? " | " : "  ·  ") grp " " val
    }
    if (long && G.rewOther)
        out .= " | " G.rewOther " unknown items"
    return out
}

; Totals since Start as [[name, amount, dot colour], ...]: Gold and Gems always, the rest once they drop.
RewardItems() {
    out := []
    for grp in RewardOrder() {
        if (!RewardAlways(grp) && !G.rew[grp])
            continue
        val := Short(G.rew[grp])
        if (G.rewSeen.Has(grp) && G.rewSeen[grp] > G.rewRead[grp] && G.rewRead[grp] > 0)
            val := "~" Short(Round(G.rew[grp] + G.rew[grp] / G.rewRead[grp] * (G.rewSeen[grp] - G.rewRead[grp])))
        look := REWARD_LOOK.Has(grp) ? REWARD_LOOK[grp] : [grp, U_MUTE]
        out.Push([look[1], String(val), look[2]])
    }
    return out
}

; Start the numbers over: games / won / lost / rejoins, last game time, rewards, the countdown to the
; next periodic rejoin (back to the full "Rejoin every"), and (while farming) the run time.
ResetStats() {
    G.missions := 0, G.wins := 0, G.fails := 0, G.rejoins := 0, G.runGames := 0, G.sinceRejoin := 0
    G.lastMission := "--:--", G.lastTaken := "--:--"
    G.sumMs := 0, G.timedGames := 0, G.bestMs := 0
    RewardsReset()
    if G.running
        G.startTick := A_TickCount
    LogLine("stats reset")
    try UpdateOverlay()
}

RewardsReset() {
    G.rew := Map()
    for grp in REWARD_ORDER
        G.rew[grp] := 0
    for grp in RAID_ORDER
        G.rew[grp] := 0
    for grp in COLOSSAL_ORDER
        G.rew[grp] := 0
    G.rewSeen := Map("Gold", 0, "Gems", 0), G.rewRead := Map("Gold", 0, "Gems", 0)
    G.rewVals := Map("Gold", [], "Gems", [])
    G.rewUnread := 0, G.rewOther := 0, G.lastDrops := ""
}

; ---------------------------- DISCONNECTS -----------------------------------
; Roblox writes its own log files in %LOCALAPPDATA%\Roblox\logs. When you get disconnected
; (lost connection, kicked, server closed) it writes "Disconnection Notification. Reason: <code>".
; Code 285 means you left on purpose (that's the macro's own Leave), so it's ignored.
; This only reads a text file on your PC - it never touches the game.
DiscCheck(force := false) {
    static file := "", pos := 0, last := 0, started := false
    if (!force && A_TickCount - last < 2000)
        return G.disc
    last := A_TickCount
    newest := "", newestT := ""
    try Loop Files EnvGet("LOCALAPPDATA") "\Roblox\logs\*Player*.log" {
        if InStr(A_LoopFileName, "CrashHandler")
            continue
        if (StrCompare(A_LoopFileTimeCreated, newestT) > 0)
            newestT := A_LoopFileTimeCreated, newest := A_LoopFileFullPath
    }
    if (newest = "") {
        started := true
        return G.disc
    }
    try {
        if (newest != file) {
            ; the log that was already there when the macro started: only new lines count
            pos := started ? 0 : FileGetSize(newest)
            file := newest
        }
        started := true
        f := FileOpen(newest, "r")
        size := f.Length
        if (size < pos)
            pos := 0
        n := Min(size - pos, 4000000)
        if (n <= 0) {
            f.Close()
            return G.disc
        }
        f.Pos := size - n
        buf := Buffer(n)
        got := f.RawRead(buf, n)
        f.Close()
        e := got                    ; only read whole lines
        while (e > 0 && NumGet(buf, e - 1, "UChar") != 10)
            e--
        if (e = 0)
            return G.disc
        pos := size - n + e
        text := StrGet(buf, e, "UTF-8")
        p := 1
        while (p := RegExMatch(text, "Disconnection Notification\. Reason: (\d+)", &m, p)) {
            if (m[1] != "285")
                G.disc := m[1]
            p += m.Len
        }
        ; newer Roblox: "Lost connection with reason : Disconnected from game, please reconnect"
        p := 1
        while (p := RegExMatch(text, "(?:Lost connection with reason ?:|Client has been disconnected with reason:) *([^\r\n]+)", &m, p)) {
            if !InStr(m[1], "Client initiated")          ; our own Leave isn't a disconnect
                G.disc := Trim(m[1])
            p += m.Len
        }
    }
    return G.disc
}

; Forget anything already in the log (used after the macro leaves/joins on purpose).
DiscFlush() {
    G.disc := ""
    DiscCheck(true)             ; reads up to the end of the log...
    G.disc := ""                ; ...and throws away what it found
}

DiscText(code) => code = "277" ? "lost connection" : code = "267" ? "kicked" : code = "279" ? "couldn't connect"
    : code = "273" ? "logged in somewhere else" : code = "288" ? "server closed"
    : IsNumber(code) ? "code " code : code

; The "Disconnected" popup on screen (title + Reconnect button). Uses the last screen grab.
DisconnectPopup() {
    try {
        return InStr(NameKey(ReadText(735, 395, 450, 50, false)), "DISCONNECTED")
            && InStr(NameKey(ReadText(965, 626, 222, 46, false)), "RECONNECT")
    }
    return false
}

; Check the screen for the popup every few seconds (reading words takes a moment).
DisconnectSeen() {
    static last := 0
    if (A_TickCount - last < 3000)
        return false
    last := A_TickCount
    Cap.Grab()
    if !DisconnectPopup()
        return false
    if (G.disc = "") {
        code := RegExReplace(ReadText(735, 535, 450, 30, false), "\D")
        G.disc := code != "" ? code : "disconnected"
    }
    return true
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

; Opens AOTR. With a launcher like Fishstrap / Bloxstrap handling roblox:// links: the game link (keeps
; their settings). Otherwise Roblox's own RobloxPlayerBeta.exe is started straight with the link - on
; some PCs roblox:// links go to an old Roblox ("This version of the Roblox app is no longer
; supported", e.g. the old Microsoft Store one) even when the Roblox they play with is the newest.
LaunchGame() {
    url := "roblox://experiences/start?placeId=" PLACE_ID
    how := LaunchWay()
    if (how[1] = "exe") {
        if ProcessExist("RobloxPlayerBeta.exe")       ; (sitting on the Roblox home page) - start it fresh
            CloseRoblox()
        LogLine("launching AOTR with " how[2])
        try {
            Run('"' how[2] '" "' url '"')
            return
        }
    }
    try Run(url)
}

; ["link", launcher] when a *strap launcher handles roblox:// links, ["exe", RobloxPlayerBeta.exe] when
; Roblox's own player can be found, else ["link", whatever handles the link].
LaunchWay() {
    cmd := ""
    try cmd := RegRead("HKCU\Software\Classes\roblox\shell\open\command")
    if (cmd = "")
        try cmd := RegRead("HKLM\Software\Classes\roblox\shell\open\command")
    if (RegExMatch(cmd, 'i)^\s*"?([^"]*?strap\.exe)', &m) && FileExist(m[1]))
        return ["link", m[1]]
    pl := RobloxExe()
    return pl != "" ? ["exe", pl] : ["link", cmd]
}

; Roblox's own player: the one seen running, else the newest one installed.
RobloxExe() {
    if (ROBLOX_EXE != "" && FileExist(ROBLOX_EXE))
        return ROBLOX_EXE
    newest := "", newestT := ""
    la := EnvGet("LOCALAPPDATA")
    for folder in [la "\Roblox\Versions", la "\Fishstrap\Versions", la "\Bloxstrap\Versions"
                 , EnvGet("ProgramFiles(x86)") "\Roblox\Versions", A_ProgramFiles "\Roblox\Versions"]
        Loop Files folder "\RobloxPlayerBeta.exe", "R"
            if (StrCompare(A_LoopFileTimeModified, newestT) > 0)
                newest := A_LoopFileFullPath, newestT := A_LoopFileTimeModified
    return newest
}

; Used to remember where the running Roblox is (ProcessGetPath). That opens Roblox's process, so since
; 2026-11-26 Duck doesn't: RobloxExe() finds the newest installed one instead. Kept so callers still work.
NoteRobloxExe(force := false) {
}

RestartRoblox() {
    CloseRoblox()
    LaunchGame()
}

CloseRoblox() {
    NoteRobloxExe(true)                   ; (where it was, to start it again)
    loop 5 {
        if !ProcessExist("RobloxPlayerBeta.exe")
            break
        ProcessClose("RobloxPlayerBeta.exe")
        Sleep 800
    }
    Sleep 3000
}

; Roblox sometimes comes back windowed after a relaunch - F11 makes it fullscreen again.
EnsureFullscreen(force := false) {
    static lastTry := 0
    if (!RobloxRunning() || IsFullscreen())
        return true
    if (!force && A_TickCount - lastTry < 20000)
        return false
    lastTry := A_TickCount
    try {
        if (WinGetMinMax("ahk_exe RobloxPlayerBeta.exe") = -1)
            WinRestore("ahk_exe RobloxPlayerBeta.exe")
        ActivateRoblox()
        Sleep 200
        Send("{F11}")
        Sleep 1500
    }
    return IsFullscreen()
}

; Roblox covers the whole screen (fullscreen, no window border).
IsFullscreen() {
    try {
        WinGetPos(&x, &y, &w, &h, "ahk_exe RobloxPlayerBeta.exe")
        return x <= 0 && y <= 0 && w >= A_ScreenWidth && h >= A_ScreenHeight
    }
    return false
}

; Before starting: check the screen size and put Roblox in fullscreen (F11) if it isn't.
PrepareScreen() {
    if !RobloxRunning()
        return true                       ; the smart rejoin opens it
    ActivateRoblox()
    Sleep 200
    if IsFullscreen()
        return true
    Status("Roblox isn't fullscreen - pressing F11")
    if !EnsureFullscreen(true) {
        Sleep 800
        EnsureFullscreen(true)            ; once more, in case the first press didn't land
    }
    if IsFullscreen()
        return true
    Status("Roblox still isn't fullscreen - press F11 in Roblox")
    Notify("Roblox isn't fullscreen and F11 didn't fix it - the macro needs fullscreen to see the game.", "", "warn")
    return false
}

; "1920x1080 · fullscreen" for the little box. ok = everything's fine.
ScreenText(&ok) {
    size := A_ScreenWidth "x" A_ScreenHeight
    wide := Abs(A_ScreenWidth / A_ScreenHeight - 16 / 9) <= 0.02
    if !RobloxRunning() {
        ok := wide
        return size (wide ? "" : " (not 16:9)") "  ·  Roblox closed"
    }
    full := IsFullscreen()
    ok := wide && full
    return size (wide ? "" : " (not 16:9)") (full ? "  ·  fullscreen" : "  ·  NOT fullscreen - F11")
}

MOD_KNOWN() {
    out := ""
    for name in MOD_LABELS
        out .= (out = "" ? "" : ", ") name
    return out
}

; The modifiers to tick for "mission" or "raid" (default: what's being farmed now).
ModTargets(mode := "") => (mode = "" ? (IsRaid() ? "raid" : "mission") : mode) = "raid" ? RAID_MOD_TARGETS : MOD_TARGETS

ModList(mode := "") {
    farming := mode = ""                  ; no mode = the list for the game being farmed right now
    mode := farming ? (IsRaid() ? "raid" : "mission") : mode
    out := []
    for name in StrSplit(ModTargets(mode), ",", " `t")
        if (name != "" && !ModLocked(StrUpper(name), mode))
            out.Push(StrUpper(name))
    if (mode = "raid") {
        rs := RaidSet()
        if rs.HasOwnProp("must")
            for m in rs.must
                if !HasVal(out, m)
                    out.Push(m)
        if rs.HasOwnProp("never") {
            keep := []
            for m in out
                if !HasVal(rs.never, m)
                    keep.Push(m)
            out := keep
        }
    }
    ; auto Time Trial turned on this run: tick it too (the panel's own list stays as you set it)
    if (farming && IsSet(G) && G.HasOwnProp("ttOn") && G.ttOn && !HasVal(out, "TIME TRIAL") && !ModLocked("TIME TRIAL", mode))
        out.Push("TIME TRIAL")
    return out
}

; "01:30" / "1:02:03" -> seconds, -1 when it isn't a time (like "--:--")
TimeSec(s) {
    if RegExMatch(s, "^(?:(\d+):)?(\d{1,2}):(\d{2})$", &m)
        return (m[1] = "" ? 0 : m[1] * 3600) + m[2] * 60 + m[3]
    return -1
}

; Auto Time Trial: how many of the last TT_OF games were faster than TT_UNDER -> [fast, counted]
TimeTrialCount() {
    fast := 0
    for sec in G.ttTimes
        if (sec < TT_UNDER)
            fast++
    return [fast, G.ttTimes.Length]
}

; Auto Time Trial, after every game: keep the game's own time, and once TT_NEED of the last TT_OF
; were faster than TT_UNDER, turn TIME TRIAL on - it gets ticked at a rejoin right after this game.
; Once on it stays on until Stop. Does nothing if TIME TRIAL is already in your modifier list.
TimeTrialCheck() {
    if (!TT_AUTO || G.ttOn)
        return
    sec := TimeSec(G.lastTaken)
    if (sec < 0)                          ; time not read: this game doesn't count either way
        return
    G.ttTimes.Push(sec)
    while (G.ttTimes.Length > TT_OF)
        G.ttTimes.RemoveAt(1)
    c := TimeTrialCount()
    LogLine(Format("time trial: {} of the last {} games faster than {}", c[1], c[2], FmtMS(TT_UNDER)))
    if (c[1] < TT_NEED)
        return
    if HasVal(ModList(), "TIME TRIAL") {  ; you already tick it yourself
        LogLine("time trial: already in the modifier list - nothing to do")
        return
    }
    G.ttOn := true
    G.forceRejoin := true
    msg := Format("{} of the last {} games were faster than {} - turning on TIME TRIAL. Rejoining to tick it.", c[1], c[2], FmtMS(TT_UNDER))
    LogLine("time trial: " msg)
    Status("Time Trial on - rejoining to tick it")
    Notify("**Time Trial on.** " msg " It stays on until you press Stop.", "", "update")
}

; A raid modifier list with the picked build's must-haves in it and its never-haves out
; (ODDBALL build: + ODDBALL. No ODDBALL build: - ODDBALL).
RaidModsFixed(list) {
    rs := RaidSet(), out := []
    for m in StrSplit(list, ",", " `t")
        if (m != "" && !(rs.HasOwnProp("never") && HasVal(rs.never, StrUpper(m))))
            out.Push(StrUpper(m))
    if rs.HasOwnProp("must")
        for m in rs.must
            if !HasVal(out, m)
                out.InsertAt(1, m)
    t := ""
    for m in out
        t .= (t = "" ? "" : ", ") m
    return t
}

; true when this modifier is always on in FREEDOM (can't be unticked, so it's never clicked)
ModLocked(name, mode) => MODS_LOCKED.Has(mode) && HasVal(MODS_LOCKED[mode], name)

; ---------------------------- TEST MODE -------------------------------------
; Any test run (--...): an error is printed and the run ends - no error box on the screen.
if (A_Args.Length && SubStr(A_Args[1], 1, 2) = "--")
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | " ex.What " | line " ex.Line "`n", "*"), ExitApp(1), 1))
; AutoHotkey64.exe AOTR-Farm.ahk --test frame1.png frame2.png ...
; Test helper: --apptest <png...>  what the in-app rejoin would do on each picture (no clicks).
if (A_Args.Length >= 2 && A_Args[1] = "--apptest") {
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | line " ex.Line "`n", "*"), ExitApp(1), 1))
    DRY_RUN := true
    for i, f in A_Args {
        if i = 1
            continue
        Cap.LoadFile(f)
        t0 := A_TickCount
        bl := ""
        for b in FindBlueButtons()
            bl .= Format(" [{},{} {}x{}]", b.x, b.y, b.w, b.h)
        t1 := A_TickCount
        res := AppPlayAOTR(false)
        FileAppend(Format("{}`tapp={}`tresult={}`tblue={} ({} ms scan, {} ms total)`n", f, RobloxAppScreen(), res
            , bl = "" ? " none" : bl, t1 - t0, A_TickCount - t0), "*", "UTF-8")
    }
    ExitApp
}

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
        if s.results {
            rw := ""
            for r in RewardsOnScreen(false)
                rw .= (rw = "" ? "" : ",") r.kind (r.amount >= 0 ? "=" r.amount : "")
            extra .= "  rewards=" rw
        }
        if (sc.name = "mods") {
            for name in MOD_LABELS {
                y := FindModLabel(MOD_LABELS[name])
                extra .= "  " name "=" (y ? y (IsTicked(y) ? "[x]" : "[ ]") : "-")
            }
        }
        claim := FindClaimButton()
        extra .= "  daily=" (DailyRewardsShowing() ? 1 : 0) " claim=" (claim ? claim[1] "," claim[2] : "-")
        FileAppend(Format("{}`tscreen={}`tresults={} hud={:.2f}`ttext={}`tpopup={}`tapp={}`tloading={}`ttick={}`t{}{}`n", f, sc.name, s.results, s.hud, TextScreen(), DisconnectPopup() ? 1 : 0, RobloxAppScreen(), LoadingShowing() ? 1 : 0, TickedAccountY(), line, extra), "*")
    }
    ExitApp
}

; AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --pctest [test map name]   (PC stats readings)
; AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --rewardtest <mission|raid> <frames...>
; prints what each reward box on the results screen is (no Detect: the panel must be at the usual place)
if (A_Args.Length >= 3 && A_Args[1] = "--rewardtest") {
    GAME_MODE := A_Args[2] = "raid" ? "raid" : "mission"
    for i, f in A_Args {
        if (i <= 2)
            continue
        Cap.LoadFile(f)
        Detect(false)                     ; sets RES_DY like a real results screen does
        rw := ""
        for r in RewardsOnScreen(false)
            rw .= (rw = "" ? "" : ", ") r.kind (r.amount >= 0 ? "=" r.amount : "")
        FileAppend(f "`t" rw "`n", "*", "UTF-8")
    }
    ExitApp
}

; AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --icongrid <1920x1080 png> <x> <y>
; prints the reward box at x, y: its rarity, what raid icon it reads as, and its 8x6 grid (for new sigs)
if (A_Args.Length >= 4 && A_Args[1] = "--icongrid") {
    GAME_MODE := "raid"
    ; (more x, y pairs may follow; "raid=female" or "raid=colossal" at the end picks the raid's drop list)
    if RegExMatch(A_Args[A_Args.Length], "i)^raid=(\w+)", &igm)
        RAID_NAME := igm[1] = "colossal" ? "COLOSSAL TITAN" : "FEMALE TITAN"
    Cap.LoadFile(A_Args[2])
    igi := 3
    while (igi + 1 <= A_Args.Length && IsNumber(A_Args[igi]) && IsNumber(A_Args[igi + 1])) {
        igx := A_Args[igi] + 0, igy := A_Args[igi + 1] + 0, igi += 2
        igs := ""
        for igc in IconGrid(igx, igy)
            igs .= (igs = "" ? "" : ";") Round(igc[1]) "," Round(igc[2]) "," Round(igc[3])
        FileAppend(igx "`t" StripRarity(igx, igy) "`t" RaidRewardKind(igx, igy) (A_Args.Length > 5 ? "" : "`t" igs) "`n", "*", "UTF-8")
    }
    ExitApp
}

if (A_Args.Length >= 1 && A_Args[1] = "--pctest") {
    t0 := A_TickCount
    o := "lenovo=" LenovoCpuTemp() "  hwinfo=" HwinfoCpuTemp() (A_Args.Length >= 2 ? "  hwinfo(test)=" HwinfoCpuTemp(A_Args[2]) : "")
       . "  cpuTemp=" CpuTemp() "  admin=" A_IsAdmin "`n" PcText(PcRead()) "`n" (A_TickCount - t0) " ms`n"
    FileAppend(o, "*", "UTF-8")
    ExitApp
}

; AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --raidtest <raid.txt>   (how the raid recording is split)
if (A_Args.Length >= 2 && A_Args[1] = "--raidtest") {
    rd := RaidInfo(LoadRecording(A_Args[2]))
    o := "cutscenes (" StrUpper(RAID_SKIP_KEY) " bursts):`n"
    for c in rd.cuts
        o .= Format("  {:.1f} - {:.1f} s  ({} presses)`n", c.first / 1000, c.last / 1000, c.n)
    o .= "rounds:`n"
    for i, r in rd.rounds {
        keys := Map(), cnt := 0
        for e in rd.ev
            if (e.t >= r.from && e.t <= r.to && e.type = "KEY_DOWN")
                keys[e.data] := 1, cnt++
        list := ""
        for kname in keys
            list .= kname " "
        o .= Format("  round {}: {:.1f} - {:.1f} s ({:.1f} s, {} key presses: {})`n", i, r.from / 1000, r.to / 1000, (r.to - r.from) / 1000, cnt, Trim(list))
    }
    o .= IsObject(rd.tail) ? Format("after the last cutscene: {:.1f} - {:.1f} s`n", rd.tail.from / 1000, rd.tail.to / 1000) : "nothing after the last cutscene`n"
    FileAppend(o, "*", "UTF-8")
    ExitApp
}

; AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --ocr "x,y,w,h;x,y,w,h" shot1.png ...   (read words in boxes)
; AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --modtest shot1.png ...   (modifier list screenshots)
; prints, per picture, where each modifier name is: by picture pattern / by text reader / ticked?
if (A_Args.Length >= 2 && A_Args[1] = "--modtest") {
    names := ["NIGHTMARE", "NO MEMORIES", "ODDBALL", "INJURY PRONE", "CHRONIC INJURIES", "FOG", "GLASS CANNON"
            , "TIME TRIAL", "FATIGUE", "EVOLUTION"]
    for i, f in A_Args {
        if i < 2
            continue
        Cap.LoadFile(f)
        txt := FindModsByText(names)
        line := f
        for n in names {
            py := MOD_LABELS.Has(n) ? FindModLabel(MOD_LABELS[n]) : 0
            ty := txt.Get(n, 0)
            if (py || ty)
                line .= "`t" n " pat=" py " text=" ty " ticked=" (IsTicked(ty ? ty : py) ? 1 : 0)
        }
        FileAppend(line "`n", "*", "UTF-8")
        for tl in OcrFile(A_Temp "\aotr-farm-mods.png", true)
            FileAppend("    [" tl.text "] x=" Round(tl.x) " y=" Round(tl.y) " h=" Round(tl.h) "`n", "*", "UTF-8")
    }
    ExitApp
}

; Test helper: --injtest <png> ...  is the INJURIES list seen, and which HEAL buttons are in it.
if (A_Args.Length >= 2 && A_Args[1] = "--injtest") {
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | line " ex.Line "`n", "*"), ExitApp(1), 1))
    for i, f in A_Args {
        if (i = 1)
            continue
        Cap.LoadFile(f)
        line := f "`tlist=" (InjuriesShowing() ? "yes" : "no") "`theals="
        for bt in FindGoldButtons(180, 1000, true)
            line .= bt.text "@" bt.x "," bt.y " "
        FileAppend(line "`n", "*", "UTF-8")
    }
    ExitApp
}

; Test helper: --viptest <code> <png> ...  prints the screen, whether the VIP box is seen and what it says.
if (A_Args.Length >= 3 && A_Args[1] = "--viptest") {
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | line " ex.Line "`n", "*"), ExitApp(1), 1))
    for i, f in A_Args {
        if (i <= 2)
            continue
        Cap.LoadFile(f)
        bt := VipBoxText()
        FileAppend(f "`tscreen=" Classify(false).name "`tbox=" (VipBoxShowing() ? "yes" : "no") "`ttext=" bt "`tsame=" (VipSame(bt, A_Args[2]) ? "yes" : "no") "`n", "*", "UTF-8")
    }
    ExitApp
}

; Test helper: --lobbyhealtest <png> ...  prints whether the lobby HEAL button is seen on each picture.
if (A_Args.Length >= 2 && A_Args[1] = "--lobbyhealtest") {
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | line " ex.Line "`n", "*"), ExitApp(1), 1))
    for i, f in A_Args {
        if (i = 1)
            continue
        Cap.LoadFile(f)
        FileAppend(f "`theal=" (LobbyHealShowing() ? "yes" : "no") "`tscreen=" TextScreen() "`n", "*", "UTF-8")
    }
    ExitApp
}

; Test helper: --kicktest <png> ...  prints the KICK buttons, the PLAYERS line and RETRY's player count.
if (A_Args.Length >= 2 && A_Args[1] = "--kicktest") {
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | " ex.What " | line " ex.Line " | " ex.Extra "`n", "*"), ExitApp(1), 1))
    for i, f in A_Args {
        if (i = 1)
            continue
        Cap.LoadFile(f)
        d := Detect(false)
        line := f "`tscreen=" TextScreen() "`tkick="
        for b in KickButtons()
            line .= b.x "," b.y " "
        line .= "`tplayers=[" PartyText() "]`tretry=" (d.results ? RetryPlayers() : "-")
        FileAppend(line "`n", "*", "UTF-8")
    }
    ExitApp
}

if (A_Args.Length >= 3 && A_Args[1] = "--ocr") {
    for i, f in A_Args {
        if i <= 2
            continue
        Cap.LoadFile(f)
        line := f
        for bx in StrSplit(A_Args[2], ";") {
            b := StrSplit(bx, ",")
            line .= "`t[" ReadText(b[1], b[2], b[3], b[4], false) "]"
        }
        FileAppend(line "`n", "*", "UTF-8")
    }
    ExitApp
}

; ---------------------------- STATE -----------------------------------------
G := {}
G.running := false
G.stop := false
G.paused := false
G.pauseShift := 0
G.state := "Ready - press " K("start") " to start"
G.missions := 0
G.server := ""                ; the lobby it last joined through: "vip", "normal" or "" (not known yet)
G.wins := 0
G.fails := 0
G.rejoins := 0
G.sinceRejoin := 0
G.startTick := 0
G.hudAt := 0
G.mode := "mission"
G.switchTo := ""                          ; !switch: the game type to rejoin into
G.lastMission := "--:--"
G.lastTaken := "--:--"                    ; the game's own TIME TAKEN on the last results screen
G.ttOn := false                           ; auto Time Trial: turned on this run (stays on until Stop)
G.ttTimes := []                           ; auto Time Trial: the last games' TIME TAKEN, in seconds
G.forceRejoin := false
G.rew := Map(), G.rewUnread := 0, G.rewOther := 0, G.lastDrops := ""   ; reward totals since Start
RewardsReset()
G.disc := ""            ; Roblox disconnect code seen in its log ("" = none)
G.runGames := 0         ; games since Start was pressed (for auto stop)
G.sumMs := 0, G.timedGames := 0, G.bestMs := 0   ; Duck's timer over the games since Start (average, fastest)
G.stopTick := 0         ; when "stop at a time" is due (A_TickCount), 0 = off
G.stopNote := ""        ; why it stopped by itself
Held := Map()
OV := ""
OVT := ""          ; the arrow button on the box (its own little window: the only part that takes clicks)
OVC := ""
SG := ""
SGC := Map()

; control panel look (F10): "Signal Flare". Survey Corps cloak green-black, the duck's orange foot
; as the ONE accent (only for what you can press and what is on), and the signal-flare colours
; (green go, yellow wait, red danger, grey idle) as a small status dot / pill.
APP_NAME := "Duck"                    ; the program's name (window title, logo, Discord, messages)
APP_TAG := "AOTR farm · Fros"         ; the small line under the name in the sidebar
APP_LOGO := A_ScriptDir "\duck.png"    ; round logo (sidebar + box); duck.ico = window and tray icon
UI_W := 880, UI_H := 680, UI_SIDE := 212, UI_CX := 236, UI_CW := 620, UI_ROW := 76
UI_S := A_ScreenDPI / 96
; "Warm obsidian + ember": one warm dark scale from the window up to hover, a 4-step text ladder,
; and ember spent like currency - solid only on the ONE main button; everything else that is "on"
; (picked tab, switch, tick, nav page) uses the soft ember tint or an elevated neutral pill.
U_BASE := "0F0E0E", U_SIDE := "0B0A0A", U_SURF := "171615", U_SURF2 := "211F1D", U_FIELD := "11100F"
U_HOV := "2B2825", U_NAVH := "161514", U_LINE := "242220", U_LINE2 := "302D2A", U_LINE3 := "443F3B"
U_RIM := "36322E", U_HI := "3D3935"                                 ; card top rim / top edge of raised controls
U_TEXT := "F4F1EC", U_BODY := "C4BEB6", U_MUTE := "8A837A", U_DIS := "57524C"
U_ACC := "E87A35", U_ACCH := "F28B49", U_ACCD := "CE6827", U_INKD := "140B04", U_ACCHI := "F6A46E"   ; ember: rest / hover / pressed / text on it / its top edge
U_TINT := "291B12", U_TINTL := "4F311D", U_TINTT := "F5A362"        ; soft ember tint: fill / edge / text + icons
U_PILL := "1E1C1A", U_SEGON := "292623"                              ; picked nav page / picked segment
; type: Segoe UI Semibold for titles, labels and buttons, Segoe UI for sentences, a monospace face
; for numbers that tick (timers, counters, keycaps, stepper values) so they never jitter.
F_HEAD := "Segoe UI Semibold", F_UI := "Segoe UI Semibold", F_BODY := "Segoe UI", F_NUM := MonoFace()
; corners: big boxes 10, buttons and fields 6, tick boxes and keycaps 4, switches fully round
; the sidebar: 5 pages. Farm Setup and Discord hold several pages, shown as tabs under the title (UI_TABS).
UI_PAGES := [["home", "Home", Chr(0xE80F), "Start, pause and watch your farm."]
           , ["farm", "Farm Setup", Chr(0xE945), "Missions, raids, rejoins and timers."]
           , ["disc", "Discord", Chr(0xE8BD), "Updates to your Discord, and control from it."]
           , ["keys", "Keys", Chr(0xE765), "The keys that control the macro."]
           , ["language", "App", Chr(0xE775), "Language, and how the app starts."]]
UI_TABS := Map("farm", [["missions", "Missions"], ["raids", "Raids"], ["rejoin", "Rejoin"], ["timeouts", "Timers"]]
             , "disc", [["discord", "Notifications"], ["remote", "Control"]])
; colours of the small in-game box (and of messages)
C_DESK := "0F0E0E", C_PAPER := "171615", C_PAPER2 := "211F1D", C_TABBG := "11100F"
C_INK := "F4F1EC", C_SOFT := "8A837A", C_MUTED := "8A837A", C_RULE := "302D2A"
C_ACC := "E87A35", C_ACCH := "F28B49", C_BLUE := "E87A35", C_RED := "E56B63"
C_GOOD := "52C482", C_BAD := "E56B63", C_AMBER := "E5B55A", C_IDLE := "9A938A"   ; status: running / stopped / paused / idle
C_GOODBG := "13261C", C_BADBG := "281515", C_AMBERBG := "261F12", C_IDLEBG := "211F1D"   ; their soft pill fills
C_BOX := "F0100F0E"                                       ; the in-game box and the messages (94% warm obsidian)
; the small in-game box: width in panel units (x DPI scale = real pixels), and what it last drew
OV_W := 316
OVS := {offscreen: false, key: "", tabKey: "", boxX: 0, ax: 0, hits: [], hover: "", quitArm: 0, pass: false, passUntil: 0, boxH: 60}
; overlay icons from Windows' own icon font (Segoe MDL2 Assets)
ICO := {play: Chr(0xE768), pause: Chr(0xE769), stop: Chr(0xE71A), eye: Chr(0xE890), gear: Chr(0xE713), hide: Chr(0xED1A)
     , quit: Chr(0xE7E8), left: Chr(0xE76B), right: Chr(0xE76C)}
UI := {page: "", pages: Map(), nav: Map(), btn: Map(), chips: [], mods: Map(), colors: Map(), deco: Map()
     , hover: 0, down: 0, gated: [], busyBtn: 0, flare: "", stampBar: "", msgBar: "", homeTop: "", hookBad: false, testBtn: "", botTestBtn: "", shareBtn: "", hookShown: false, botShown: false, botBtn: "", botOn: false, admin: false, filling: false, pic: true, pcs: true, stopOn: false, mode: "mission", raid: "FEMALE TITAN", lang: "auto", rmods: Map(), bg: ""
     , title: "", sub: "", stamp: "", keyHint: "", sentence: "", stateTxt: "", mainBtn: "", homeHelp: "", homeBox: "", resetBtn: "", resetArm: 0, rjOn: true, mrOn: true, mtPic: "", rtPic: "", mbuild: "divine", rjPic: "", triesPic: "", timerPics: [], ttAuto: false, ttPic: ""
     , gameBig: "", gameLim: "", lastTxt: "", rewTxt: "", dots: "", dotsTxt: "", autoTxt: "", hookBtn: ""
     , lastTab: Map(), homeTab: "log", guide: "closed", homeBase: Map(), homeDeco: [], homeChips: [], homeRun: "", homeDy: 0
     , homeBoxH: 262, homeTabs: [], guideCard: "", guideHead: "", guideX: "", guideBody: "", guideTour: "", visBtn: ""
     , tipGui: "", tipFor: 0, tipOwner: "", shot: false}

; ---- the build check --------------------------------------------------------------
; The first time someone farms Missions or Raids, Duck shows the build that mode is made for and
; asks "Did you follow the build as it is?". Only "Yes, I followed it" starts farming; after that it
; never asks again for that mode (until its id changes, e.g. for a new build). The Missions and
; Raids pages can show it again any time. Click a picture = see it big. The pictures live next to Duck.
BUILD_ASK := Map(
    ; Female Titan - the user's December 2026 build (goes with the December recording, Female Raid.txt).
    ; The old Zuma build and its No ODDBALL swaps are gone; the new id makes everyone see it once.
    ; (-2, 2026-12-03: skill paths are Right, Left, Left - new pictures, so everyone sees it once more)
    "raid", {id: "fritzfem-dmg-2", key: "RaidBuildHide", page: "See it again on the Raids page."
        , why: "The Female Titan recording is made for this build. Follow it as it is.", paths: "RIGHT  ·  LEFT  ·  LEFT"
        , pics: [[A_ScriptDir "\raid-build.png", "The build"], [A_ScriptDir "\raid-build-skills.png", "Skills"]
               , [A_ScriptDir "\raid-build-stats.png", "Stats"]]
        , checks: ["My perks: Avatar of Ymir, Stormwrath, Immortal, 15th Commander, Adaptation, Font of Inspiration"
                 , "My shifter skills are Seismic Shock, Heatwave, Tectonic Quake"
                 , "My skills and memories match the picture"
                 , "Scorched Cloak + Colossal Scars, both 2x Shift Damage"
                 , "My skill paths are Right, Left, Left"]},
    ; Colossal Titan (ABERRANT) - the user's build, 2026-12-02. Shown once the pictures are in the Duck folder.
    ; (-2: perk / shifter skill names on the pictures, the stats picture, Feathered Bicorn under the Crown)
    "raid-colossal", {id: "colossal-beast-2", key: "RaidBuildHide", page: "See it again on the Raids page."
        , why: "Colossal works best with this build. Leave FATIGUE off - keeping the Crown is worth more.", paths: "RIGHT  ·  LEFT  ·  LEFT"
        , pics: [[A_ScriptDir "\raid-colossal-build.png", "The build"], [A_ScriptDir "\raid-colossal-skills.png", "Skills"]
               , [A_ScriptDir "\raid-colossal-stats.png", "Stats"]
               , [A_ScriptDir "\raid-colossal-crown.png", "Artifacts"], [A_ScriptDir "\raid-colossal-necklace.png", "Necklace"]]
        , checks: ["My perks: Flame Rhapsody, Stormwrath, Immortal, 15th Commander, Font of Vitality + Inspiration"
                 , "My shifter skills are Boulder Launch, Perfect Game, Royal Cry, Terraforming Strike"
                 , "My skills and memories match the picture"
                 , "Crown (or Feathered Bicorn, untested) + Crystal Necklace, both 2x Crit Damage"
                 , "My skill paths are Right, Left, Left"]},
    ; (-2, 2026-12-03: skill paths Right, Right, Left added, so everyone sees it once more)
    "mission", {id: "outskirts-blood-divine-2", key: "MissionBuildHide", page: "See it again on the Missions page."
        , why: "Outskirts works best with this build. Blood Awakening and Divine Decree are a must.", paths: "RIGHT  ·  RIGHT  ·  LEFT"
        , pics: [[A_ScriptDir "\mission-build-game.png", "In the game"], [A_ScriptDir "\mission-build-swaps.png", "What you can swap"]]
        , checks: ["Blood Awakening is in my memories", "Divine Decree is in my memories", "My perks match the picture"
                 , "My skills match the picture", "My Divine perks match the picture, or I used the swaps shown"
                 , "My artifacts match the picture, or I used the Scarf / Cloak swap"
                 , "My skill paths are Right, Right, Left"]},
    ; the user's old macro (No Divine perks, no Legendary memories) - pictures from the user, 2026-11-20
    ; (-2, 2026-12-03: + artifacts picture (Feathered Bicorn + Cloak, both TS) and skill paths Right, Right, Left)
    "mission-nodivine", {id: "outskirts-nodivine-2", key: "MissionBuildHide", page: "See it again on the Missions page."
        , why: "No Divine perks or Legendary memories needed. Gear Intermediate: some do better without it - try both."
        , paths: "RIGHT  ·  RIGHT  ·  LEFT"
        , pics: [[A_ScriptDir "\mission-nodivine-perks.png", "Perks"], [A_ScriptDir "\mission-nodivine-skills.png", "Skills"]
               , [A_ScriptDir "\mission-nodivine-memories.png", "Memories"], [A_ScriptDir "\mission-nodivine-artifacts.png", "Artifacts"]]
        , checks: ["My perks match the Perks picture", "My skills match the Skills picture", "My memories match the Memories picture"
                 , "My artifacts: Feathered Bicorn + Cloak, both TS Damage", "My skill paths are Right, Right, Left"]})
RB := {gui: "", zoom: "", mode: "", key: "", btn: Map(), hover: 0, down: 0, onYes: "", ticks: Map(), startE: "", note: ""
    , never: false, pass: false}   ; never = "Don't show this again" ticked; pass = just said yes: let Start through
HB := {gui: "", kind: "", btn: Map(), hover: 0, down: 0}   ; the setup guide window (Discord link / Discord control)
TU := {gui: "", page: 1, seen: 0, lockEnd: 0, must: false, btn: Map(), hover: 0, down: 0, bg: "", back: "", next: "", W: 0, H: 0, boxPic: ""}   ; the quick tour
; the tour's pages in order (TourDraw draws each one). "allowed" + "staff" = is Duck allowed (2026-11-26).
TOUR_ORDER := [1, "macro", "allowed", "staff", "worries", "screen", 2, 3, 4, 5, 6, 7]
TOUR_PAGES := TOUR_ORDER.Length

DllCall("winmm\timeBeginPeriod", "UInt", 1)
OnExit(Cleanup)

; Test helper: AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --shot <folder>
; renders every control panel page off-screen to PNGs, then exits.
if (A_Args.Length >= 2 && A_Args[1] = "--shot") {
    for a in A_Args                               ; lang=fil etc: render in that language
        if RegExMatch(a, "^lang=(\w+)$", &mm)
            LANG := mm[1]
        else if (a = "raid=colossal")                 ; draw the Raids page for Colossal Titan
            RAID_NAME := "COLOSSAL TITAN", LoadRaidSet()
        else if (a = "raid=nooddball")                ; draw the Raids page for Female Titan, No ODDBALL
            RAID_NAME := "FEMALE TITAN", RAID_BUILD := "nooddball", LoadRaidSet()
    ; a test run never shows an error box (it would hang): write it to error.txt and quit
    OnError((ex, *) => (FileAppend(ex.Message " | " ex.What " | line " ex.Line " | " ex.Extra "`n", A_Args[2] "\error.txt"), ExitApp(1), 1))
    G.missions := 12, G.wins := 11, G.fails := 1, G.rejoins := 1, G.lastMission := "01:08"
    G.state := "Fighting", G.hudAt := A_TickCount - 42000, G.sinceRejoin := 12
    G.running := true, G.startTick := A_TickCount - (2 * 3600 + 14 * 60) * 1000
    G.rew["Gold"] := 238100000, G.rewSeen["Gold"] := 477, G.rewRead["Gold"] := 470
    G.rew["Gems"] := 46000, G.rew["Scrolls"] := 274, G.rew["Epic perks"] := 1178, G.rew["Legendary perks"] := 148
    G.rew["Mythical perks"] := 12, G.rew["Serums"] := 31, G.rew["Parchments"] := 9, G.rew["Support fragments"] := 2
    G.lastDrops := "Gold +505103, Gems +193, Epic perks +1, Epic perks +1, Epic perks +1, Scrolls +1"
    UI.shot := true
    HomeLog(Lng("Started") "  ·  Outskirts  ·  Divine", "good")
    HomeLog(Lng("Game {1} won", 10) "  ·  01:07  ·  Gold +498211", "good")
    HomeLog(TS("Game went past 1:30 - rejoining"), "warn")
    HomeLog(Lng("Game {1} lost", 11) "  ·  01:30", "bad")
    HomeLog(Lng("Game {1} won", 12) "  ·  01:08  ·  Gold +505103", "good")
    BuildOverlay(true)
    OVPaint(A_Args[2] "\overlay.png")
    OV_VIEW := "small"
    OVTabPaint(A_Args[2] "\overlay-tab.png")
    OV_VIEW := "full"
    Toast(Lng("Box hidden"), [{key: "F5", text: Lng("brings it back")}], "info", 1, A_Args[2] "\toast-hidden.png")
    Toast(Lng("Paused"), [{key: "F6", text: Lng("resumes")}], "warn", 1, A_Args[2] "\toast-paused.png")
    Toast(Lng("Farming started"), Lng("Raids") "  ·  Female Titan", "good", 1, A_Args[2] "\toast-started.png")
    Toast(Lng("It sees: {1}", "RESULTS  (WIN)"), [{mono: "HUD 0.02   Leave 0.91   Modifiers 0.10"}, {mono: "Retry 0.95   Border 0.88   Title 0.12"}
        , {mono: "Menus  lobby 0.10  map 0.05  mods 0.02  raidmap 0.01"}, {mono: "       raidparty 0.00  home 0.00  accounts 0.00"}
        , Lng("Screen {1}x{2}", 1920, 1080)]
        , "info", 1, A_Args[2] "\toast-sees.png")
    Toast(Lng("Can't start farming"), "Can't read the fight recording Outskirts Mission.txt - the file is missing. Pick it again on the Missions page.", "bad", 1, A_Args[2] "\toast-bad.png")
    Toast(Lng("Your screen isn't 16:9"), Lng("It's {1}x{2}. The screen checks are made for 16:9 (like 1920x1080), so they may miss.", 1280, 1024), "warn", 1, A_Args[2] "\toast-warn.png")
    Toast("Discord  ·  !stop", Lng("from {1}", "Fros"), "info", 1, A_Args[2] "\toast-discord.png")
    G.state := "Rejoin: daily rewards - claiming today's reward, then closing the box so PLAY can be pressed"
    G.paused := true
    OVPaint(A_Args[2] "\overlay-long.png")
    G.state := "Fighting", G.paused := false
    OVS.quitArm := A_TickCount
    OVPaint(A_Args[2] "\overlay-quit.png")
    OVS.quitArm := 0
    G.running := false
    OVPaint(A_Args[2] "\overlay-idle.png")
    G.running := true
    TipShow(Lng("Settings"), "F10", 0, 0, 0, 0, "ov", A_Args[2] "\tip-settings.png")
    TipShow(Lng("Previews what the bot detects on screen right now."), "", 0, 0, 0, 0, "panel", A_Args[2] "\tip-vision.png")
    if (A_Args.Length >= 3 && A_Args[3] = "live") {
        ; show the box on screen for a moment and grab that corner like the screen checks do
        OVS.offscreen := false, OVS.key := ""
        OVPaint()
        Sleep 700
        Cap.Grab()
        Cap.SaveCrop(A_Args[2] "\overlay-live.png", REF_W - 460, 40, 460, 520)
        ExitApp
    }
    ; the very first open, exactly like F10 does it: Home must be fully painted straight away
    PanelOpen("x-4000 y100 w" UI_W " h" UI_H " NoActivate")
    Sleep 120
    PanelShot(A_Args[2] "\panel-firstopen.png")
    for pg in ["home", "missions", "raids", "rejoin", "discord", "remote", "timeouts", "keys", "language"] {
        UIShowPage(pg)
        Sleep 250
        PanelShot(A_Args[2] "\panel-" pg ".png")
    }
    ; every button / switch / tick box on two pages drawn as if the mouse were on it
    for pg in ["home", "rejoin"] {
        UIShowPage(pg)
        for hwnd, e in UI.btn
            if (e.pg = pg || e.kind = "nav")
                UIPaint(e, true)
        Sleep 250
        PanelShot(A_Args[2] "\panel-" pg "-hover.png")
    }
    ; the other states: pressed (mouse held on Pause), busy (sending a test message), a problem (bad link)
    UIShowPage("home")
    UI.down := UI.mainBtn.Hwnd, UI.hover := UI.mainBtn.Hwnd
    UIPaint(UI.btn[UI.mainBtn.Hwnd], true)
    Sleep 250
    PanelShot(A_Args[2] "\panel-home-pressed.png")
    UIBtnText(UI.resetBtn, "Click again to reset")
    Sleep 150
    PanelShot(A_Args[2] "\panel-home-reset.png")
    UIBtnText(UI.resetBtn, "Reset stats")
    UIHomeTab("rew")
    Sleep 200
    PanelShot(A_Args[2] "\panel-home-rewards.png")
    UIHomeTab("log")
    UI.guide := "open", UIHomeRelayout()
    Sleep 250
    PanelShot(A_Args[2] "\panel-home-guide.png")
    UI.guide := "gone", UIHomeRelayout()
    Sleep 250
    PanelShot(A_Args[2] "\panel-home-noguide.png")
    UI.guide := "closed", UIHomeRelayout()
    keepRj := REJOIN_EVERY
    REJOIN_EVERY := 0, UI.rjOn := false
    UIRepaintChips(), UISettingPics()
    UIShowPage("rejoin")
    Sleep 250
    PanelShot(A_Args[2] "\panel-rejoin-off.png")
    REJOIN_EVERY := keepRj, UI.rjOn := keepRj > 0
    UIRepaintChips(), UISettingPics()
    UI.down := 0, UI.hover := 0
    UIShowPage("discord")
    UIBusy(UI.testBtn, true)
    SetMsg("Sending...", true, C_AMBER)
    Sleep 250
    PanelShot(A_Args[2] "\panel-discord-busy.png")
    UIBusy(UI.testBtn, false)
    UI.hookBad := true
    UIRenderBg("discord")
    SetMsg(Lng("That Discord link doesn't look right yet - it starts with https://discord.com/api/webhooks/"), false)
    Sleep 250
    PanelShot(A_Args[2] "\panel-discord-error.png")
    UI.hookBad := false
    ; Home before the first game (How to start), in Raids mode
    G.running := false, G.missions := 0, GAME_MODE := "raid", UI.mode := "raid"
    HLOG.items := [], HLOG.seq++
    UIRepaintChips()
    UIShowPage("home")
    Sleep 250
    PanelShot(A_Args[2] "\panel-home-start.png")
    ; the build question (the first time in a mode), with the mouse on a picture and on Yes, and both pictures big
    DiscordLook(true)
    Sleep 300
    PanelShot(A_Args[2] "\discord-look.png", RB.gui)
    BuildAskClose()
    shotBuild := MISSION_BUILD
    for mb in ["mission", "mission-nodivine", "raid"] {
        m := mb = "raid" ? "raid" : "mission"
        MISSION_BUILD := mb = "mission-nodivine" ? "nodivine" : "divine"
        if !BUILD_ASK.Has(BuildKey(m))                ; Colossal Titan has no build pictures yet
            continue
        BuildAsk(m, "", true)
        Sleep 250
        PanelShot(A_Args[2] "\build-" mb ".png", RB.gui)
        for hwnd, e in RB.btn
            if (e.kind = "ink" || (e.kind = "thumb" && InStr(e.pic, BUILD_ASK[mb].pics[1][1])))
                RBPaint(e, true)
        Sleep 150
        PanelShot(A_Args[2] "\build-" mb "-hover.png", RB.gui)
        loop BUILD_ASK[mb].pics.Length {
            i := A_Index
            BuildZoom(i, true)
            Sleep 300
            PanelShot(A_Args[2] "\build-" mb "-zoom" i ".png", RB.zoom)
        }
        try RB.zoom.Destroy()
        BuildAskCheck(true)
        Sleep 250
        PanelShot(A_Args[2] "\build-" mb "-check.png", RB.gui)
        BuildCheckToggle(1)
        BuildCheckDone()
        Sleep 150
        PanelShot(A_Args[2] "\build-" mb "-check-1.png", RB.gui)
        loop BUILD_ASK[mb].checks.Length - 1
            BuildCheckToggle(A_Index + 1)
        Sleep 150
        PanelShot(A_Args[2] "\build-" mb "-check-all.png", RB.gui)
        BuildAskClose()
    }
    MISSION_BUILD := shotBuild
    ; the webhook guide
    HookHelp(true)
    Sleep 250
    PanelShot(A_Args[2] "\hookhelp.png", HB.gui)
    HookHelpClose()
    BotGuide(true)
    Sleep 250
    PanelShot(A_Args[2] "\bothelp.png", HB.gui)
    HookHelpClose()
    ; switch the language while the window is open (it rebuilds itself), back on Missions
    GAME_MODE := "mission"
    UI.lang := CurLang() = "es" ? "id" : "es"
    LANG := UI.lang
    SG.Hide()                      ; (hidden, so the rebuild doesn't pop the window up on screen)
    UIRebuild()
    BuildPanel()
    FillSettings()
    SG.Show("x-4000 y100 w" UI_W " h" UI_H " NoActivate")
    UIShowPage("missions")
    Sleep 300
    PanelShot(A_Args[2] "\panel-after-switch.png")
    ExitApp
}

; Test helper: AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --raidsim <raid.txt> <bar.png> <nobar.png> <results.png> <logdir>
; Plays the raid with NO input against a made-up timeline of screens: round 1 short, a flash of
; the bar inside a cutscene, round 2 longer than its recording, round 3, final cutscene, results.
SIM := {cur: 0, t0: 0, frames: [], plan: []}
if (A_Args.Length >= 6 && A_Args[1] = "--raidsim") {
    DRY_RUN := true
    LOG_DIR := A_Args[6]
    SIM.frames := [A_Args[3], A_Args[4], A_Args[5]]
    SIM.plan := [[12, 1], [3, 2], [1, 1], [2, 2], [30, 1], [3, 2], [9, 1], [3, 2], [999, 3]]   ; [seconds, picture]
    for xa in A_Args                      ; extra=<png> adds picture 4, 5 ... for the plan
        if RegExMatch(xa, "^extra=(.+)$", &xm)
            SIM.frames.Push(xm[1])
    if (A_Args.Length >= 7 && RegExMatch(A_Args[7], "^plan=(.+)$", &pm)) {   ; plan=45:1,3:2,... (seconds:picture)
        SIM.plan := []
        for step in StrSplit(pm[1], ",")
            SIM.plan.Push(StrSplit(step, ":"))
    }
    Cap.DefineProp("Grab", {call: SimGrab})
    simRaid := LoadRaid(A_Args[2])
    SIM.t0 := A_TickCount
    G.running := true, G.mode := "raid", G.hudAt := A_TickCount
    SIM.keys := []
    simR := PlayRaid(simRaid)
    FileAppend("PlayRaid -> " simR " after " Round((A_TickCount - SIM.t0) / 1000, 1) " s`n", "*")
    prevK := -99999, prevName := ""      ; each run of the same key: first press, last press, count
    runStart := 0, runN := 0
    for kv in SIM.keys {
        if (kv[2] != prevName || kv[1] - prevK > 1500) {
            if runN
                FileAppend(Format("  {} x{} {:.1f}-{:.1f} s`n", prevName, runN, runStart / 1000, prevK / 1000), "*")
            prevName := kv[2], runStart := kv[1], runN := 0
        }
        runN++, prevK := kv[1]
    }
    if runN
        FileAppend(Format("  {} x{} {:.1f}-{:.1f} s`n", prevName, runN, runStart / 1000, prevK / 1000), "*")
    ExitApp
}
SimGrab(this) {
    t := (A_TickCount - SIM.t0) / 1000, at := 0
    for step in SIM.plan {
        at += step[1]
        if (t < at) {
            if (SIM.cur != step[2]) {
                Cap.LoadFile(SIM.frames[step[2]])
                SIM.cur := step[2]
            }
            return
        }
    }
}

; Test helper: AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --cardtest <webhook url> <picture>
; sends two sample Discord cards (with and without a picture), then exits.
if (A_Args.Length >= 3 && A_Args[1] = "--cardtest") {
    G.missions := 262, G.wins := 262, G.runGames := 262, G.rejoins := 6, G.lastMission := "01:02"
    G.startTick := A_TickCount - (6 * 3600 + 27 * 60) * 1000, G.sinceRejoin := 7
    G.rew["Gold"] := 82000000, G.rewSeen["Gold"] := 262, G.rewRead["Gold"] := 243
    G.rew["Gems"] := 25090, G.rew["Scrolls"] := 130, G.rew["Epic perks"] := 640, G.rew["Legendary perks"] := 28
    G.rew["Mythical perks"] := 3, G.rew["Serums"] := 18, G.rew["Support fragments"] := 2, G.rew["Slimes"] := 3
    FileAppend(SendWebhook(A_Args[2], "", A_Args[3], DiscordCard("update", "", true, true)) "`n", "*")
    FileAppend(SendWebhook(A_Args[2], "", "", DiscordCard("warn", "This game went past **1:30** - looks stuck, joining back.", false, false)) "`n", "*")
    WEBHOOK := A_Args[2], HOT_C := 40              ; the hot warning (low limit so it fires), to the test link only
    PcHotCheck()
    ExitApp
}

; Test helper: AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --bottest <api base> <seconds> <log dir>
; talks to a pretend Discord (a local test server) for a while, then prints what happened.
if (A_Args.Length >= 4 && A_Args[1] = "--bottest") {
    DISCORD_API := A_Args[2], BOT_TOKEN := "test-token", BOT_CHANNEL := "123", BOT_ON := true
    WEBHOOK := "", LOG_DIR := A_Args[4]
    G.running := true, G.startTick := A_TickCount - 60000, G.state := "Fighting"
    G.missions := 6, G.wins := 6, G.rew["Gold"] := 5870000, G.sinceRejoin := 3   ; something for !reset to clear
    r := BotCheck()
    FileAppend("check: " r[1] " " r[2] "`n", "*", "UTF-8")
    SetTimer(BotTick, 250)
    Sleep A_Args[3] * 1000
    FileAppend("games: " G.missions "  won: " G.wins "  gold: " G.rew.Get("Gold", 0) "  to rejoin: " (REJOIN_EVERY - G.sinceRejoin) "  run time: " (A_TickCount - G.startTick) // 1000 " s`n", "*", "UTF-8")
    FileAppend("state: " BOT.state "  last: " BOT.last "  paused: " G.paused "  stop: " G.stop "  rejoin: " G.forceRejoin
        . "  waiting: " BOT.pending.Length "`n", "*", "UTF-8")
    ExitApp
}

; Test helper: AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --cheststest <png...>
; prints whether each picture is the CHESTS screen and the gold buttons found on it (no clicks).
if (A_Args.Length >= 2 && A_Args[1] = "--cheststest") {
    for i, f in A_Args {
        if (i = 1)
            continue
        Cap.LoadFile(f)
        s := Detect(false)
        out := f "`n  chests screen: " (ChestsShowing() ? "yes" : "no") "   finish bar: " (FinishBarShowing() ? "yes" : "no") "   injuries list: " (InjuriesShowing() ? "yes" : "no")
            . "   results: " (s.results ? "yes (panel " s.dy " px)" : "no") "`n"
        for bt in FindGoldButtons(560, 1075, false, true)
            out .= Format("  button {} at {}, {} ({} px wide)`n", bt.text, bt.x, bt.y, bt.w)
        FileAppend(out, "*", "UTF-8")
    }
    ExitApp
}

; Test helper: --healsim <results-with-HEAL png> <injuries png> <results png> <logdir>
; runs HealInjuries with NO input: results with HEAL 3 s, the INJURIES list 5 s, then plain results.
if (A_Args.Length >= 5 && A_Args[1] = "--healsim") {
    DRY_RUN := true
    LOG_DIR := A_Args[5]
    SIM.frames := [A_Args[2], A_Args[3], A_Args[4]]
    late := A_Args.Length >= 6 && A_Args[6] = "late"     ; HEAL shows up 2 s after the results
    SIM.plan := late ? [[2, 3], [3, 1], [5, 2], [999, 3]] : [[3, 1], [5, 2], [999, 3]]
    Cap.DefineProp("Grab", {call: SimGrab})
    SIM.t0 := A_TickCount
    Cap.Grab(), Detect(false)
    FileAppend("results panel " RES_DY " px`n", "*")
    simR := HealInjuries(late ? 3000 : 0)
    FileAppend("HealInjuries -> " simR " after " Round((A_TickCount - SIM.t0) / 1000, 1) " s, panel now " RES_DY " px`n", "*")
    ExitApp
}

; Test helper: --lobbyhealsim <lobby png> <injuries png> <logdir>  runs LobbyHeal with NO input:
; the lobby (with HEAL) for 3 s, then the INJURIES list.
if (A_Args.Length >= 4 && A_Args[1] = "--lobbyhealsim") {
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | line " ex.Line "`n", "*"), ExitApp(1), 1))
    DRY_RUN := true
    LOG_DIR := A_Args[4]
    SIM.frames := [A_Args[2], A_Args[3]]
    SIM.plan := [[3, 1], [999, 2]]
    if (A_Args.Length >= 5) {             ; or a plan: ... <logdir> <secs>:<png> <secs>:<png> ...
        SIM.frames := [], SIM.plan := []
        for i, a in A_Args
            if (i >= 5 && RegExMatch(a, "^([\d.]+):(.+)$", &pm))
                SIM.frames.Push(pm[2]), SIM.plan.Push([Number(pm[1]), SIM.frames.Length])
    }
    Cap.DefineProp("Grab", {call: SimGrab})
    SIM.t0 := A_TickCount
    Cap.Grab()
    simR := LobbyHeal()
    FileAppend("LobbyHeal -> " simR " after " Round((A_TickCount - SIM.t0) / 1000, 1) " s`n", "*")
    ExitApp
}

; Test helper: --vipsim <code> <logdir> <secs>:<png> <secs>:<png> ...  runs VipJoin with NO input
; on those pictures in turn (the last one stays).
if (A_Args.Length >= 4 && A_Args[1] = "--vipsim") {
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | line " ex.Line "`n", "*"), ExitApp(1), 1))
    DRY_RUN := true
    VIP_CODE := VipClean(A_Args[2]), LOG_DIR := A_Args[3]
    for i, a in A_Args
        if (i >= 4 && RegExMatch(a, "^([\d.]+):(.+)$", &pm))
            SIM.frames.Push(pm[2]), SIM.plan.Push([Number(pm[1]), SIM.frames.Length])
    Cap.DefineProp("Grab", {call: SimGrab})
    SIM.t0 := A_TickCount
    Cap.Grab()
    simR := VipJoin()
    FileAppend("VipJoin -> " simR " after " Round((A_TickCount - SIM.t0) / 1000, 1) " s`n", "*")
    ExitApp
}

; Test helper: --informaaltest  prints the InformaalTask folders it finds and whether each has a link (never the link).
if (A_Args.Length >= 1 && A_Args[1] = "--informaaltest") {
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | line " ex.Line "`n", "*"), ExitApp(1), 1))
    t0 := A_TickCount
    for d in InformaalDirs()
        FileAppend(d "`tlink=" (InformaalHook(d) != "" ? "yes" : "no") "`n", "*", "UTF-8")
    FileAppend("took " (A_TickCount - t0) " ms`n", "*")
    ExitApp
}

; Test helper: --tourshot <dir> [lang=xx]  draws every page of the quick tour (off-screen) as tour-N.png.
if (A_Args.Length >= 2 && A_Args[1] = "--tourshot") {
    for a in A_Args
        if RegExMatch(a, "^lang=(\w+)$", &mm)
            LANG := mm[1]
    OnError((ex, *) => (FileAppend(ex.Message " | " ex.What " | line " ex.Line " | " ex.Extra "`n", A_Args[2] "\error.txt"), ExitApp(1), 1))
    TOUR_DONE := false
    OVS.offscreen := true
    BuildOverlay(true)
    Tour(true)
    loop TOUR_PAGES {
        TourShow(A_Index)
        Sleep 250
        PanelShot(A_Args[2] "\tour-" A_Index ".png", TU.gui)
    }
    TU.lockEnd := 0, TourBtns()
    Sleep 150
    PanelShot(A_Args[2] "\tour-" TOUR_PAGES "-open.png", TU.gui)
    FileAppend("closes while it must be read: " (TourClose() = true ? "no" : "yes") "`n", A_Args[2] "\result.txt")
    TourNext()
    FileAppend("after the last Next: done=" TOUR_DONE " window=" (TU.gui ? "open" : "closed") "`n", A_Args[2] "\result.txt")
    ExitApp
}

; Test helper: --locktest  loads both recordings and every build picture the way Duck does (locked or not)
; and prints what it got.
if (A_Args.Length >= 1 && A_Args[1] = "--locktest") {
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | line " ex.Line "`n", "*"), ExitApp(1), 1))
    GpStart()
    for rec in [COMBAT_FILE, RAID_FILE]
        FileAppend(rec "`t" (FileExist(RecPath(rec)) ? "plain" : FileExist(RecPath(rec) ".lock") ? "LOCKED" : "missing")
            . "`tevents=" LoadRecording(rec).Length "`n", "*", "UTF-8")
    FileAppend("raid rounds=" LoadRaid(RAID_FILE).rounds.Length "`n", "*", "UTF-8")
    lw := 0, logo := GpImg(APP_LOGO)
    if logo
        DllCall("gdiplus\GdipGetImageWidth", "Ptr", logo, "UInt*", &lw)
    FileAppend("duck.png`t" (FileExist(APP_LOGO) ? "plain" : FileExist(APP_LOGO ".lock") ? "LOCKED" : "missing") "`twidth=" lw
        . "`ticon=" (DuckIcon(32) ? "made" : "NONE") "`n", "*", "UTF-8")
    tn := 0, tl := 0, tok := 0
    Loop Files A_ScriptDir "\tour\*.*" {
        nm := RegExReplace(A_LoopFileName, "\.lock$")
        tn++, tl += A_LoopFileName != nm
        img := GpImg(A_ScriptDir "\tour\" nm), iw := 0
        if img
            DllCall("gdiplus\GdipGetImageWidth", "Ptr", img, "UInt*", &iw)
        tok += iw = 640
    }
    FileAppend("tour pictures: " tn "  locked: " tl "  open fine: " tok "`n", "*", "UTF-8")
    for bkey, b in BUILD_ASK
        for pic in b.pics {
            lp := LangPic(pic[1]), iw := 0
            img := GpImg(lp)
            if img
                DllCall("gdiplus\GdipGetImageWidth", "Ptr", img, "UInt*", &iw)
            SplitPath(lp, &nm)
            FileAppend(nm "`t" (FileExist(lp) ? "plain" : FileExist(lp ".lock") ? "LOCKED" : "missing") "`twidth=" iw "`n", "*", "UTF-8")
        }
    ExitApp
}

; Test helper: --launchtest  prints how AOTR would be opened on this PC (it doesn't open anything).
if (A_Args.Length >= 1 && A_Args[1] = "--launchtest") {
    OnError((ex, *) => (FileAppend("ERROR " ex.Message " | line " ex.Line "`n", "*"), ExitApp(1), 1))
    cmd := ""
    try cmd := RegRead("HKCU\Software\Classes\roblox\shell\open\command")
    NoteRobloxExe(true)
    how := LaunchWay()
    FileAppend("link handler: " cmd "`nrunning Roblox: " (ROBLOX_EXE = "" ? "(none)" : ROBLOX_EXE) "`nnewest installed: " RobloxExe()
        . "`nDuck would open AOTR with: " how[1] "  (" how[2] ")`n", "*", "UTF-8")
    ExitApp
}

; Test helper: --makeshare  - makes the share copy + zip (same as the App page button) and prints the zip path.
if (A_Args.Length >= 1 && A_Args[1] = "--makeshare") {
    FileAppend("zip: " MakeShareCopy() "`n", "*", "UTF-8")
    ExitApp
}

; Test helper: --skilltest <png...>  (1920x1080) - each slot's brightness and ready / not, in order
; (the "ready" level each slot has shown so far carries on from picture to picture, like in a raid).
if (A_Args.Length >= 2 && A_Args[1] = "--skilltest") {
    for i, f in A_Args {
        if (i = 1)
            continue
        Cap.LoadFile(f)
        o := f
        loop 5
            o .= Format("   {}: {:.0f} {}", A_Index, SkillBright(A_Index), SkillReady(A_Index) ? "READY" : "not")
        FileAppend(o "`n", "*", "UTF-8")
    }
    ExitApp
}

; Test helper: --raidcardtest <webhook url>  sends one raid update card with EVERY Female Titan raid drop
; (sample numbers), so the grouped rewards list can be seen in Discord. Then exits.
if (A_Args.Length >= 2 && A_Args[1] = "--raidcardtest") {
    GAME_MODE := "raid", G.mode := "raid"
    RewardsReset()
    G.missions := 184, G.wins := 184, G.runGames := 184, G.rejoins := 4, G.lastMission := "02:03", G.lastTaken := "01:30"
    G.startTick := A_TickCount - (8 * 3600 + 1 * 60) * 1000, G.sinceRejoin := 10
    for rwk, rwv in Map("Gold", 67419750, "Epic perks", 216, "Legendary perks", 129, "Mythical perks", 17, "Rings", 519
        , "Fractured Surge", 91, "Annie's Attire", 85, "Rain Ponchos", 63, "Blue Lightning", 73, "Hoodies", 72
        , "Female Shards", 27, "Blazing Veil", 39, "Keys", 108, "Counter Guard", 1, "Female Serums", 2
        , "Female Scars", 16, "Crystal Necklaces", 11, "Void's Call", 2, "Noxious Blood", 1, "Pugilist", 1, "Thunderous Attunement", 1, "Scarlet Blossoms", 3
        , "Body fragments", 5, "Defense fragments", 4, "Support fragments", 3, "Offense fragments", 7, "Gems", 120)
        G.rew[rwk] := rwv
    if (A_Args.Length >= 3 && A_Args[3] = "colossal") {     ; --raidcardtest <url> colossal: the Colossal Titan drops
        RAID_NAME := "COLOSSAL TITAN"
        RewardsReset()
        for rwk, rwv in Map("Gold", 31220000, "Rare perks", 96, "Epic perks", 241, "Legendary perks", 58, "Mythical perks", 9
            , "Sleeping Masks", 412, "Warrior's Attire", 197, "Sweaters", 61, "Scorched Cloaks", 4, "Mushroom Clouds", 22
            , "Superheated", 19, "Atomic Bombs", 33, "Colossal Scars", 6, "Colossal Shards", 47, "Keys", 88
            , "Colossal Serums", 2, "Mythic Vessels", 3, "Pugilist", 1)
            G.rew[rwk] := rwv
    }
    G.rewSeen["Gold"] := 184, G.rewRead["Gold"] := 184, G.rewOther := 1
    FileAppend(SendWebhook(A_Args[2], "", "", DiscordCard("test", "Test - every " StrTitle(RAID_NAME) " raid drop (sample numbers).", false, true)) "`n", "*")
    ExitApp
}

; Test helper: --timetest <png...>  prints the TIME TAKEN read from each results picture, then exits.
if (A_Args.Length >= 2 && A_Args[1] = "--timetest") {
    for i, f in A_Args {
        if (i = 1)
            continue
        Cap.LoadFile(f)
        s := Detect(false)
        FileAppend(f "`tresults=" s.results " dy=" RES_DY "`ttime=" TimeTaken(false) "`n", "*", "UTF-8")
    }
    ExitApp
}

; Test helper: --tttest <logdir> <need> <of> <under sec> <times...>  feeds game times ("01:28", "--:--")
; to the auto Time Trial check and prints what it decides after each game. No Discord, no input.
if (A_Args.Length >= 6 && A_Args[1] = "--tttest") {
    WEBHOOK := "", LOG_DIR := A_Args[2], GAME_MODE := "raid", G.mode := "raid", G.running := true
    TT_AUTO := true, TT_NEED := A_Args[3] + 0, TT_OF := A_Args[4] + 0, TT_UNDER := A_Args[5] + 0
    for i, tm in A_Args {
        if (i <= 5)
            continue
        G.lastTaken := tm, G.forceRejoin := false
        TimeTrialCheck()
        ttc := TimeTrialCount()
        ttl := ""
        for ttn in ModList()
            ttl .= (ttl = "" ? "" : ",") ttn
        FileAppend(Format("game {:2} {:6} fast {}/{}  on={} rejoin={}  mods={}`n", i - 5, tm, ttc[1], ttc[2], G.ttOn, G.forceRejoin, ttl), "*", "UTF-8")
    }
    ExitApp
}

; Test helper: --rewtable  prints the raid "Rewards since Start" text with sample numbers, then exits.
if (A_Args.Length >= 1 && A_Args[1] = "--rewtable") {
    G.running := true, G.mode := "raid"
    RewardsReset()
    for rwk, rwv in Map("Gold", 67419750, "Epic perks", 216, "Legendary perks", 129, "Mythical perks", 17, "Rings", 519
        , "Fractured Surge", 91, "Annie's Attire", 85, "Rain Ponchos", 63, "Blue Lightning", 73, "Hoodies", 72
        , "Female Shards", 27, "Blazing Veil", 39, "Keys", 108, "Counter Guard", 1, "Female Scars", 16
        , "Crystal Necklaces", 11, "Scarlet Blossoms", 3, "Body fragments", 5, "Support fragments", 3
        , "Offense fragments", 7, "Mythic Vessels", 2)
        G.rew[rwk] := rwv
    FileAppend(RewardsTable() "`n---`n", "*", "UTF-8")
    G.rew["Counter Guard"] := 0, G.rew["Female Serums"] := 1, G.rewOther := 1
    FileAppend(RewardsTable() "`n", "*", "UTF-8")
    ExitApp
}

; Test helper: --chestsim <chests png> <results png> <logdir> [<secs>:<png> ...]
; runs HandleChests with NO input: the chest screen for 8 s, then the results screen - or the plan given.
if (A_Args.Length >= 4 && A_Args[1] = "--chestsim") {
    DRY_RUN := true
    LOG_DIR := A_Args[4]
    SIM.frames := [A_Args[2], A_Args[3]]
    SIM.plan := [[8, 1], [999, 2]]
    if (A_Args.Length >= 5) {
        SIM.frames := [], SIM.plan := []
        for i, a in A_Args
            if (i >= 5 && RegExMatch(a, "^([\d.]+):(.+)$", &pm))
                SIM.frames.Push(pm[2]), SIM.plan.Push([Number(pm[1]), SIM.frames.Length])
    }
    Cap.DefineProp("Grab", {call: SimGrab})
    SIM.t0 := A_TickCount
    G.running := true, G.mode := "raid", G.hudAt := A_TickCount
    simR := HandleChests()
    FileAppend("HandleChests -> " simR " after " Round((A_TickCount - SIM.t0) / 1000, 1) " s`n", "*")
    ExitApp
}

; Test helper: --videosim <frames folder> <fps> <after png> <logdir>
; Plays a recording as the screen, in real time: the folder's *.jpg (sorted by name, one per frame of
; <fps>), then <after png> for good. Runs the END of a raid on it with NO input: round 3 by skills,
; the cutscene, the chests. Log lines start with the video time. (Made for a friend's RDP clip.)
VSIM := {files: [], fps: 24, t0: 0, cur: 0, after: ""}
VideoGrab(this) {
    i := Floor((A_TickCount - VSIM.t0) * VSIM.fps / 1000) + 1
    f := i <= VSIM.files.Length ? VSIM.files[i] : VSIM.after
    if (f != VSIM.cur) {
        Cap.LoadFile(f)
        VSIM.cur := f
    }
}
if (A_Args.Length >= 5 && A_Args[1] = "--videosim") {
    DRY_RUN := true
    LOG_DIR := A_Args[5]
    Loop Files A_Args[2] "\*.jpg"
        VSIM.files.Push(A_LoopFileFullPath)
    VSIM.fps := Number(A_Args[3]), VSIM.after := A_Args[4]
    Cap.DefineProp("Grab", {call: VideoGrab})
    G.running := true, G.mode := "raid"
    rs := RoundSkills(3)
    VSIM.t0 := A_TickCount
    G.hudAt := A_TickCount - 100000       ; (the clip starts late in round 3)
    LogLine(Format("video: {} frames at {} fps = {:.1f} s", VSIM.files.Length, VSIM.fps, VSIM.files.Length / VSIM.fps))
    r := PlaySkillRound(rs.prio, 0, 3)
    LogLine("round 3 -> " r)
    if (r = "cut") {
        r := SkipCutscene()
        LogLine("cutscene -> " r)
        if (r = "chests")
            r := HandleChests()
    }
    LogLine("end -> " r)
    FileAppend("videosim -> " r "`n", "*")
    ExitApp
}

; Test helper: AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --seestest <1920x1080 png> <out png>
; makes the F9 "It sees" message for that picture and saves it instead of showing it.
if (A_Args.Length >= 3 && A_Args[1] = "--seestest") {
    OnError((ex, *) => (FileAppend(ex.Message " | line " ex.Line "`n", A_Args[3] ".error.txt"), ExitApp(1), 1))
    Cap.LoadFile(A_Args[2])
    Cap.DefineProp("Grab", {call: (*) => 0})
    TOASTW.save := A_Args[3]
    ShowDetection()
    ExitApp
}

; Test helper: AutoHotkey64.exe AOTR-Farm-V4-Fros.ahk --toastdemo <log file>
; shows one message on screen (fade in, wait, fade out), then exits.
if (A_Args.Length >= 2 && A_Args[1] = "--toastdemo") {
    OnError((ex, *) => (FileAppend(ex.Message " | line " ex.Line "`n", A_Args[2]), ExitApp(1), 1))
    Toast(Lng("Box hidden"), [{key: K("hide"), text: Lng("brings it back")}], "info", 2000)
    Sleep 1000
    FileAppend("shown: " DllCall("IsWindowVisible", "Ptr", TOASTW.gui.Hwnd) "`n", A_Args[2])
    Sleep 1700
    FileAppend("after: " DllCall("IsWindowVisible", "Ptr", TOASTW.gui.Hwnd) "`n", A_Args[2])
    ExitApp
}

; any 16:9 screen works (1920x1080, 2560x1440, 1366x768, 3840x2160 ...); other shapes may not
if (Abs(A_ScreenWidth / A_ScreenHeight - 16 / 9) > 0.02)
    Toast(Lng("Your screen isn't 16:9"), Lng("It's {1}x{2}. The screen checks are made for 16:9 (like 1920x1080), so they may miss.", A_ScreenWidth, A_ScreenHeight), "warn", 10000)

if FileExist(A_ScriptDir "\duck.ico")
    TraySetIcon(A_ScriptDir "\duck.ico")
else if (trayIco := DuckIcon(DllCall("GetSystemMetrics", "Int", 49)))   ; share copies: drawn from the locked logo
    TraySetIcon("HICON:" trayIco)
A_IconTip := APP_NAME " - AOTR farm"
OV_VIEW := "full"                         ; always start with the small box showing (F5 tucks / hides it after)
BuildOverlay()
SetTimer(UpdateOverlay, 1000)
SetTimer(BotTick, 250)                    ; picks up Discord's answers within 1/4 s
A_TrayMenu.Insert("1&", "Settings (" K("panel") ")", ShowSettings)
A_TrayMenu.Insert("2&", "Show / hide the box (" K("hide") ")", OVCycle)
A_TrayMenu.Insert("3&", "Make a copy to share", (*) => (MakeShareCopy(), 0))
A_TrayMenu.Insert("4&", "Reset stats", (*) => (ResetStats(), Toast(Lng("Stats reset"), "", "info"), 0))
A_TrayMenu.Insert("5&")
; double-clicking the tray duck opens Duck's window, not AutoHotkey's debug window ("Open")
try A_TrayMenu.Delete("&Open")
A_TrayMenu.Default := "1&"

; ---------------------------- HOTKEYS ---------------------------------------
RegisterHotkeys()
if !TOUR_DONE                             ; first time: the quick tour (it can't be skipped)
    SetTimer(Tour.Bind(false), -600)
LogLine("Opened - " DuckWho())            ; which script wrote this log (not an old V1/V2 copy)
LogLine("PC: " PcInfoText())
LogLine("Settings: " SettingsText())
DUCK_OPENED := true                       ; (Cleanup logs "Closed" only for a real Duck, not tests)
OnError(LogError)                         ; any error box: its text goes in the log too
SetTimer(FocusWatch, 1000)                ; Roblox not in front / minimized / Windows locked -> log


; ---- detailed log helpers --------------------------------------------------------------------
; The PC: Windows, scaling, screens, language.
PcInfoText() {
    mons := 1
    try mons := MonitorGetCount()
    return Format("Windows {} ({}) · scaling {}% · {} screen(s) · main screen {}x{} · language {} · {}"
        , A_OSVersion, A_Is64bitOS ? "64-bit" : "32-bit", Round(A_ScreenDPI / 96 * 100), mons
        , A_ScreenWidth, A_ScreenHeight, A_Language
        , DllCall("GetSystemMetrics", "Int", 0x1000) ? "IN A REMOTE DESKTOP SESSION" : "not remote desktop")
}

; Every setting that changes how Duck plays (no Discord link, bot token or VIP code - only on/off).
SettingsText() {
    t := "mode " GAME_MODE
    try t .= " · missions: build " MissionBuildName() ", recording " COMBAT_FILE ", anchor " COMBAT_ANCHOR_MS " ms, max "
        . FmtMS(MISSION_TIMEOUT_MS // 1000) ", extra keys [" OVERTIME_KEYS "], modifiers [" MOD_TARGETS "]"
    try t .= " · raids: " RAID_NAME " " RAID_DIFF ", recording " RAID_FILE ", max " FmtMS(RAID_TIMEOUT_MS // 1000)
        . ", skills [" RAID_SKILLS "], round wait [" RAID_ROUND_WAIT "], replay [" RAID_REPLAY "], extra keys ["
        . RAID_OVERTIME_KEYS "], modifiers [" RAID_MOD_TARGETS "], chest tries " CHEST_TRIES
    try t .= " · rejoin every " REJOIN_EVERY " games, stop after " MAX_REJOIN_TRIES " failed rejoins " (STOP_ON_FAILS ? "on" : "off")
        . " · VIP server " (VIP_CODE != "" ? "set" : "not set") " · auto time trial " (TT_AUTO ? "on" : "off")
        . " · auto stop " (STOP_AFTER_GAMES > 0 ? "after " STOP_AFTER_GAMES " games" : "-") (STOP_AT_ON ? " at " STOP_AT : "")
        . " · Discord " (WEBHOOK != "" ? "on" : "off") " · bot " (BOT_ON ? "on" : "off") " · box " OV_VIEW
        . " · language " LANG " · run as admin " (RUN_ADMIN ? "on" : "off") (A_IsAdmin ? " (is admin)" : " (not admin)")
    return t
}

; The program in front (name only - window titles can be private).
ActiveProgram() {
    try return WinGetProcessName("A")
    return "nothing"
}

; Roblox's window: size, fullscreen, minimized, in front or not.
RobloxWinText() {
    if !(hw := WinExist("ahk_exe RobloxPlayerBeta.exe"))
        return "Roblox: not open"
    x := y := w := h := 0, mm := 0
    try WinGetPos(&x, &y, &w, &h, hw)
    try mm := WinGetMinMax(hw)
    return Format("Roblox: window {}x{} at {},{} ({}) · {} · {}", w, h, x, y
        , (w >= A_ScreenWidth && h >= A_ScreenHeight) ? "fullscreen" : "NOT fullscreen"
        , mm = -1 ? "MINIMIZED" : mm = 1 ? "maximized" : "normal"
        , WinActive(hw) ? "in front" : "NOT in front (" ActiveProgram() " is)")
}

; Is Windows locked, or the remote desktop disconnected? (No input desktop to switch to.)
DesktopLocked() {
    hd := DllCall("OpenInputDesktop", "UInt", 0, "Int", 0, "UInt", 0x100, "Ptr")
    if hd
        DllCall("CloseDesktop", "Ptr", hd)
    return !hd
}

; Once a second while farming: log when Roblox stops being the window in front (keys then go to
; another program), gets minimized, or Windows gets locked / the remote desktop disconnects - and
; when it's fine again. Only changes are logged.
FocusWatch() {
    static lostAt := 0, minAt := 0, lockAt := 0
    if (!G.running || IsHeld()) {
        lostAt := minAt := lockAt := 0
        return
    }
    if DesktopLocked() {
        if !lockAt {
            lockAt := A_TickCount
            LogLine("PROBLEM: Windows is locked or the remote desktop got disconnected / minimized - keys and screen pictures can't reach the game")
        }
    } else if lockAt {
        LogLine(Format("Windows desktop is back after {:.1f} s", (A_TickCount - lockAt) / 1000))
        lockAt := 0
    }
    if !(hw := WinExist("ahk_exe RobloxPlayerBeta.exe"))
        return
    mm := 0
    try mm := WinGetMinMax(hw)
    if (mm = -1) {
        if !minAt {
            minAt := A_TickCount
            LogLine("PROBLEM: the Roblox window is minimized")
        }
    } else if minAt {
        LogLine(Format("Roblox window is back (was minimized {:.1f} s)", (A_TickCount - minAt) / 1000))
        minAt := 0
    }
    if !WinActive(hw) {
        if !lostAt {
            lostAt := A_TickCount
            LogLine("PROBLEM: Roblox isn't the window in front (" ActiveProgram() " is) - keys go there, not to the game")
        }
    } else if lostAt {
        LogLine(Format("Roblox is in front again (after {:.1f} s)", (A_TickCount - lostAt) / 1000))
        lostAt := 0
    }
}

; An error AutoHotkey would show in a box: write it in the log too (the box still shows).
LogError(ex, mode) {
    try LogLine("ERROR: " ex.Message " | " ex.What " | line " ex.Line (ex.Extra != "" ? " | " ex.Extra : "")
        . " | while: " G.state)
    return 0
}

; Which Duck wrote a log: script file, folder, when the file was last saved, AutoHotkey version,
; screen size, remote desktop or not. Logged when Duck opens and on every Start, so a log a friend
; sends says which copy they ran (old V1 / V2 macros never write this line).
DuckWho() {
    saved := "?"
    try saved := FormatTime(FileGetTime(A_ScriptFullPath, "M"), "yyyy-MM-dd HH:mm")
    return Format("{} file: {} in {} (saved {}) · AutoHotkey {} · screen {}x{} · remote desktop: {}{}"
        , APP_NAME, A_ScriptName, A_ScriptDir, saved, A_AhkVersion, A_ScreenWidth, A_ScreenHeight
        , DllCall("GetSystemMetrics", "Int", 0x1000) ? "yes" : "no", A_IsAdmin ? " · admin" : "")
}

RegisterHotkeys() {
    static now := Map()                   ; action -> hotkey it's on right now
    static exitName := "E&xit"            ; AutoHotkey's own Exit line in the tray menu
    fns := Map("start", StartMacro, "pause", TogglePause, "stop", StopMacro, "check", ShowDetection, "panel", ShowSettings, "hide", OVCycle
             , "quit", QuitDuck)
    for act, hk in now
        try Hotkey("$" hk, "Off")
    now.Clear()
    for act, hk in KEYS {
        try {
            Hotkey("$" hk, fns[act], "On")
            now[act] := hk
        }
    }
    try A_TrayMenu.Rename("1&", "Settings (" K("panel") ")")
    try A_TrayMenu.Rename("2&", "Show / hide the box (" K("hide") ")")
    try {
        A_TrayMenu.Rename(exitName, "Exit (" K("quit") ")")
        exitName := "Exit (" K("quit") ")"
    }
}

; Close Duck key (F12 by default): same as Exit in the tray menu. Cleanup lets go of held keys.
QuitDuck(*) {
    ExitApp
}

; Nice name for a key: "^F8" -> "Ctrl+F8"
KeyText(hk) {
    base := RegExReplace(hk, "^[\^!+#]+")
    mods := SubStr(hk, 1, StrLen(hk) - StrLen(base))
    out := ""
    if InStr(mods, "^")
        out .= "Ctrl+"
    if InStr(mods, "!")
        out .= "Alt+"
    if InStr(mods, "+")
        out .= "Shift+"
    if InStr(mods, "#")
        out .= "Win+"
    return out (StrLen(base) = 1 ? StrUpper(base) : base)
}
K(act) => KeyText(KEYS[act])

; ---------------------------- MAIN LOOP -------------------------------------
StartMacro(*) {
    if G.running
        return
    if !TOUR_DONE {                                ; the quick tour comes first (only once)
        Tour()
        return
    }
    pass := RB.pass, RB.pass := false
    if (!pass && !BuildOk(GAME_MODE)) {           ; shows the build and asks (every Start, unless hidden)
        BuildAsk(GAME_MODE, () => (RB.pass := true, StartMacro(), ActivateRoblox()))
        return
    }
    G.stop := false
    G.paused := false
    if (OV_VIEW != "full")            ; the box is out of sight: say it here
        Toast(Lng("Farming started"), GAME_MODE = "raid" ? Lng("Raids") "  ·  " RaidTitle() : MissionWhere(), "good")
    LogLine("Start pressed - " (GAME_MODE = "raid" ? "Raids, recording " RAID_FILE
        : "Missions (" MissionBuildName() "), recording " COMBAT_FILE) " - " DuckWho())
    LogLine(RobloxWinText())
    SetTimer(MainLoop, -1)
}

TogglePause(*) {
    if !G.running
        return
    G.paused := !G.paused
    HomeLog(Lng(G.paused ? "Paused" : "Resumed"), G.paused ? "warn" : "good")
    if (OV_VIEW != "full" && G.paused)
        Toast(Lng("Paused"), [{key: K("pause"), text: Lng("resumes")}], "warn")
    else if (OV_VIEW != "full")
        Toast(Lng("Resumed"), "", "good")
}

StopMacro(*) {
    if !G.running
        return
    G.stop := true
    G.paused := false
    Status("Stopping...")
    if (OV_VIEW != "full")
        Toast(Lng("Stopping..."))
}

MainLoop() {
    G.running := true
    G.startTick := A_TickCount
    CpuUse()                                   ; start measuring CPU use from here
    G.mode := GAME_MODE                        ; Missions or Raids, fixed until Stop
    raidMode := G.mode = "raid"
    raid := "", raidFile := "", combat := ""
    try {
        if raidMode {
            raid := LoadRaid(RAID_FILE)
            raidFile := RAID_FILE
        } else
            combat := LoadRecording(COMBAT_FILE)
    } catch as err {
        Toast(Lng("Can't start farming"), err.Message, "bad", 9000)
        G.running := false
        Status("Idle - fix the error and press " K("start"))
        return
    }
    combatFile := COMBAT_FILE
    HomeLog(Lng("Started") "  ·  " TargetText(G.mode), "good")
    G.runGames := 0
    G.sumMs := 0, G.timedGames := 0, G.bestMs := 0
    RewardsReset()
    G.ttOn := false, G.ttTimes := []           ; auto Time Trial counts from Start
    G.stopTick := StopTick()
    G.stopNote := ""
    DiscFlush()
    rejoinFails := 0
    retryFails := 0
    loadTimeout := LOAD_TIMEOUT_MS
    hudQpc := 0

    pendingPing := ""

    ActivateRoblox()
    PrepareScreen()
    if G.forceRejoin {
        G.forceRejoin := false
        next := "rejoin"
    } else {
        Status("Looking at the screen...")
        if !RobloxRunning() {
            Status("Roblox isn't open - opening it")
            st := "lobby"                 ; straight to joining a game
        } else if (Detect().state = "other" && LobbyMenuShowing()) {
            Status("In the AOTR lobby - joining a game")
            st := "lobby"                 ; straight to the rejoin steps, no 15 s wait
        } else
            st := WaitForState(["results", "mission"], 15000)
        next := st = "results" ? "results" : st = "mission" ? "midmission" : st = "stop" ? "stop" : "rejoin"
    }
    Notify((raidMode ? "Raids: **" RaidTitle() "** with **" RaidName() "** (" raid.rounds.Length " rounds). " : "")
        . "Rejoins every **" REJOIN_EVERY "** games, max **" FmtMS(GameLimitMs() // 1000) "** per " (raidMode ? "raid" : "game")
        . (STOP_AFTER_GAMES > 0 || STOP_AT_ON ? ", " AutoStopText() : "") ".", "", "start")

    while !G.stop && next != "stop" {
        switch next {
            case "results":
                if G.hudAt {
                    ; a mission we were tracking just ended: count it
                    Sleep 700
                    if raidMode                    ; after the chests the panel grows in slowly:
                        WaitPanelStill(3500)       ; read the rewards only once it stops moving
                    s := Detect()
                    if (WEBHOOK != "" && WEBHOOK_PICTURE)
                        SaveShot("last-results", false)   ; the screen Detect() just looked at
                    try TallyRewards()            ; what dropped (same picture)
                    G.missions++
                    G.runGames++
                    G.sinceRejoin++
                    if s.win
                        G.wins++
                    else
                        G.fails++
                    G.lastMission := FmtTime(A_TickCount - G.hudAt)
                    if s.win {                     ; average / fastest: won games only
                        gms := A_TickCount - G.hudAt
                        G.sumMs += gms, G.timedGames++
                        G.bestMs := G.bestMs ? Min(G.bestMs, gms) : gms
                    }
                    G.lastTaken := TimeTaken()     ; the game's own clock (same still picture)
                    LogLine("game " G.missions " time: game says " G.lastTaken ", Duck's timer " G.lastMission
                        . " · result: " (s.win ? "won" : "NOT won (no gold title)") " · games " G.missions ", wins " G.wins
                        . ", rejoins " G.rejoins ", games since rejoin " G.sinceRejoin)
                    HomeLog(Lng(s.win ? "Game {1} won" : "Game {1} lost", G.missions) "  ·  " G.lastMission
                        . (RegExMatch(G.lastDrops, "Gold \+[^,]+", &gm) ? "  ·  " gm[0] : ""), s.win ? "good" : "bad")
                    TimeTrialCheck()               ; fast enough for a while? then Time Trial on (rejoins below)
                    G.hudAt := 0
                    if (WEBHOOK_EVERY > 0 && Mod(G.missions, WEBHOOK_EVERY) = 0)
                        pendingPing := "yes"       ; sent once the next mission is loading
                }
                ; a HEAL button under the panel: heal first - only if it's there right now, no waiting.
                ; (One that shows up a moment late is caught by ClickRetry, just before it clicks.)
                HealInjuries()
                why := AutoStopDue()
                if (why != "") {
                    G.stopNote := why          ; the "stopped" message below says why
                    next := "stop"
                    continue
                }
                if (G.forceRejoin || (REJOIN_EVERY > 0 && G.sinceRejoin >= REJOIN_EVERY)) {
                    G.forceRejoin := false
                    if pendingPing != "" {
                        Notify("", ShotPath("last-results"), "update", true)
                        pendingPing := ""
                    }
                    next := "rejoin"
                    rejoinFails := 0
                    continue
                }
                ; someone else in this game (RETRY 0/2 ...)? Retry would wait for their vote - make a
                ; new game instead (the rejoin kicks anyone who joins it)
                if (Detect().results && (rp := RetryPlayers()) > 1 && (Sleep(300), Detect().results && RetryPlayers() > 1)) {
                    LogLine("someone else is in this game (RETRY shows " rp " players) - making a new game")
                    SaveSnapshot("someone-in-game")
                    Status("Someone else is in this game - making a new one")
                    next := "rejoin"
                    rejoinFails := 0
                    continue
                }
                Status("Clicking Retry")
                try {                          ; what the results screen looked like when Retry was pressed
                    Detect()
                    Cap.SavePng(LOG_DIR "\results-before-retry.png")
                }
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
                    next := (retryFails >= 3 || G.disc != "" || !RobloxRunning()) ? "rejoin" : "results"
                    continue
                }
                if pendingPing != "" {
                    Notify("", ShotPath("last-results"), "update", true)
                    pendingPing := ""
                }
                loadTimeout := LOAD_TIMEOUT_MS
                next := "loading"

            case "loading":
                Status(raidMode ? "Loading raid - skipping the first cutscene" : "Loading mission...")
                PcHotCheck()
                loadAt := A_TickCount
                r := WaitLoading(loadTimeout, raidMode ? RAID_SKIP_KEY : "")
                LogLine(Format("loading -> {} after {:.1f} s", r, (A_TickCount - loadAt) / 1000))
                if (r = "mission") {
                    LogLine(Format("game {} started (ability bar seen) · {}", G.missions + 1, RobloxWinText()))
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
                    if (r = "menu") {
                        ; AOTR sent us back to the menus instead of starting the game
                        Status("Sent back to the menu - joining back now")
                        Notify("Got sent back to the menu while loading - joining back now.", SaveShot("sent-to-menu"), "warn")
                    } else if (r = "frozen" || r = "timeout") {
                        Status("Loading got stuck - restarting Roblox")
                        SaveSnapshot("load-stuck")
                        Notify("The loading screen got stuck - restarting Roblox and joining back.", SaveShot("load-stuck"), "warn")
                    }
                    next := "rejoin"
                }

            case "combat":
                if raidMode {
                    if (raidFile != RAID_FILE) {      ; a new raid file was picked in the panel
                        try {
                            raid := LoadRaid(RAID_FILE)
                            raidFile := RAID_FILE
                        }
                    }
                    r := PlayRaid(raid)
                } else {
                    if (combatFile != COMBAT_FILE) {      ; a new fight file was picked in the panel
                        try {
                            combat := LoadRecording(COMBAT_FILE)
                            combatFile := COMBAT_FILE
                        }
                    }
                    Status("Fighting")
                    r := PlayTimeline(combat, COMBAT_ANCHOR_MS, 1e12, COMBAT_ANCHOR_MS, hudQpc, true)
                }
                if (r = "timeout")
                    GameTooLong()
                LogLine(Format("fight -> {} after {:.1f} s", r, (A_TickCount - G.hudAt) / 1000))
                next := r = "results" ? "results" : r = "stop" ? "stop" : (r = "crash" || r = "timeout") ? "rejoin" : "overtime"

            case "overtime":
                Status("Waiting for the mission to end")
                r := WaitForResultsOvertime(Max(G.hudAt + GameLimitMs(), A_TickCount + 30000))
                if (r = "timeout")
                    GameTooLong()
                next := r = "results" ? "results" : r = "stop" ? "stop" : "rejoin"

            case "midmission":
                Status("Already in a mission - waiting for it to end")
                G.hudAt := A_TickCount
                r := WaitForState(["results"], GameLimitMs())
                if (r = "timeout")
                    GameTooLong()
                next := r = "results" ? "results" : r = "stop" ? "stop" : "rejoin"

            case "rejoin":
                rejoinFails++
                if (STOP_ON_FAILS && rejoinFails > MAX_REJOIN_TRIES) {
                    Status("Stuck - stopped after " MAX_REJOIN_TRIES " rejoin attempts")
                    Notify("**Stuck - the macro stopped.** " MAX_REJOIN_TRIES " rejoins in a row didn't reach a game.", SaveShot("stuck"), "bad", true)
                    next := "stop"
                    continue
                }
                G.rejoins++
                G.sinceRejoin := 0
                G.hudAt := 0
                if (G.HasOwnProp("switchTo") && G.switchTo != "" && G.switchTo != G.mode) {
                    ; !switch from Discord: this rejoin goes into the other game type
                    try {
                        if (G.switchTo = "raid")
                            raid := LoadRaid(RAID_FILE), raidFile := RAID_FILE
                        else
                            combat := LoadRecording(COMBAT_FILE), combatFile := COMBAT_FILE
                        G.mode := G.switchTo, raidMode := G.mode = "raid"
                        G.ttTimes := []        ; the other game type: its times count fresh
                        LogLine("switched to " ModeName(G.mode))
                        Notify("Switched to **" ModeName(G.mode) "** - joining it now.", "", "update")
                    } catch as err {
                        LogLine("switch failed: " err.Message)
                        Notify("Couldn't switch to " ModeName(G.switchTo) ": " err.Message, "", "warn")
                    }
                    G.switchTo := ""
                }
                Status("Rejoining (attempt " rejoinFails ")")
                if (rejoinFails > 1 && (STOP_ON_FAILS || rejoinFails <= 3 || !Mod(rejoinFails, 5)))   ; never stopping: not every try
                    Notify("Something went wrong - rejoin attempt " rejoinFails (STOP_ON_FAILS ? " of " MAX_REJOIN_TRIES "."
                        : " (stopping is off - it keeps trying)."), "", "warn")
                ReleaseAll()
                if (G.disc != "") {
                    ; disconnected: the game is frozen on a popup, so start Roblox fresh
                    Status("Disconnected (" DiscText(G.disc) ") - restarting Roblox")
                    Notify("Got **disconnected** from Roblox (" DiscText(G.disc) ") - restarting it and joining back.", SaveShot("disconnected"), "warn")
                    CloseRoblox()
                    G.disc := ""
                }
                rjAt := A_TickCount
                r := SmartRejoin()
                LogLine(Format("rejoin -> {} after {:.1f} s", r, (A_TickCount - rjAt) / 1000))
                DiscFlush()         ; our own Leave/relaunch isn't a disconnect
                if (r = "fail")
                    continue        ; try again (counts as a failed rejoin)
                Status("Rejoin done - waiting for the mission")
                loadTimeout := LOAD_TIMEOUT_MS + 30000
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
    if (G.stopNote != "") {
        Status("Stopped by itself - " G.stopNote)
        Notify("Stopped by itself - " G.stopNote ".", ShotPath("last-results"), "stop", true)
    } else {
        if InStr(G.state, "Stuck") != 1
            Status("Stopped - press " K("start") " to start")
        Notify("", "", "stop", true)
    }
}

; No picture to judge a cutscene by: none at all, or Roblox isn't the window in front - then what's
; on screen can be another window over the game (Snipping Tool dims the whole screen), not a cutscene.
CutBlind(s) => s.blind || (!DRY_RUN && !WinActive("ahk_exe RobloxPlayerBeta.exe"))

; Shift lock's key (Roblox: Ctrl). Pressing it again turns shift lock off.
IsLockKey(k) => RegExMatch(k, "i)^[LR]?(Control|Ctrl)$")

; Play recorded events. Event time `anchorMs` happens at `startQpc`.
; Returns "done", "results" (results screen showed up) or "stop".
PlayTimeline(ev, fromMs, toMs, anchorMs, startQpc, watchResults) {
    global KS
    KS := {n: 0, off: 0, first: [], t0: NowMs(), late: 0}
    r := PlayTimelineRun(ev, fromMs, toMs, anchorMs, startQpc, watchResults)
    KeysLog("recording", r)
    return r
}

; Raid round played from the recording (round 1 up to its 5, or a whole round): same log line.
; again = the same round once more with no cutscene between (see PlayRoundRun).
PlayRound(ev, fromMs, toMs, waitMs := 0, again := false) {
    global KS
    if (waitMs < 0)                            ; a minus wait: start that much further into the round
        fromMs := Min(toMs, fromMs - waitMs), waitMs := 0
    KS := {n: 0, off: 0, first: [], t0: NowMs() + waitMs, late: 0}
    r := PlayRoundRun(ev, fromMs, toMs, waitMs, again)
    KeysLog("raid round recording", r)
    return r
}

; One log line for a recording just played: presses, how late the latest one was, presses that went
; in while Roblox wasn't the window in front, and the first presses with their times.
KeysLog(what, r) {
    if (!KS.n && r = "done")
        return
    first := ""
    for x in KS.first
        first .= (first = "" ? "" : ", ") x
    LogLine(Format("{} played {:.1f} s -> {}: {} presses, the latest {} ms late{} · first: {}"
        , what, (NowMs() - KS.t0) / 1000, r, KS.n, Round(KS.late)
        , KS.off ? " · " KS.off " PRESSES WENT IN WHILE ROBLOX WASN'T IN FRONT" : DRY_RUN ? "" : " · Roblox in front for all"
        , first = "" ? "-" : first))
}

PlayTimelineRun(ev, fromMs, toMs, anchorMs, startQpc, watchResults) {
    shift0 := G.pauseShift
    lastCheck := 0, lastChestLook := 0, lastSkip := 0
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
                    Sleep 150                 ; make sure: look once more
                    if (Detect().state = "results") {
                        ReleaseAll()
                        return "results"
                    }
                }
                if (CHEST_WATCH && now - lastChestLook >= 500) {
                    lastChestLook := now
                    if ChestsShowing() {
                        ReleaseAll()
                        return "chests"
                    }
                }
                if (SKIP_WATCH && now - lastSkip >= 200 && SkipShowing()) {
                    lastSkip := now           ; a cutscene: skip it (the recording keeps going meanwhile)
                    TapKey(RAID_SKIP_KEY)
                }
                if (G.hudAt && A_TickCount - G.hudAt > GameLimitMs()) {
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
            if rem <= 0 {
                if (-rem > KS.late && (e.type = "KEY_DOWN" || e.type = "MOUSE_DOWN"))
                    KS.late := -rem           ; this press goes in late (PC busy / screen checks slow)
                break
            }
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

; Roblox closed, crashed or disconnected (only acted on with the smart rejoin, which can relaunch it).
Crashed() => !DRY_RUN && (!RobloxRunning() || DiscCheck() != "" || DisconnectSeen())

; After Retry / a rejoin: wait for the game to start. Returns "mission", "results", "menu"
; (AOTR put us back on a menu screen), "crash", "timeout" or "stop".
WaitLoading(timeoutMs, skipKey := "") {
    static menus := ["home", "slot", "title", "lobbytrade", "lobby", "mode", "map", "raidmap", "party", "raidparty", "mods"]
    deadline := A_TickCount + timeoutMs
    menuSince := 0
    loadSince := 0
    lastLook := 0
    lastTap := 0
    loop {
        if G.stop
            return "stop"
        if IsHeld() {
            deadline += PauseHold()
            menuSince := 0
        }
        st := Detect().state
        if (st = "mission" || st = "results")
            return st
        if Crashed()
            return "crash"
        if (skipKey != "" && A_TickCount - lastTap >= 150) {
            TapKey(skipKey)
            lastTap := A_TickCount
        }
        if (A_TickCount - lastLook >= 1000) {
            lastLook := A_TickCount
            name := Classify(false).name           ; same picture Detect() just took
            if HasVal(menus, name) {
                if !menuSince
                    menuSince := A_TickCount
                ; the party / modifiers screen can show for a moment after START, so give it longer
                if (A_TickCount - menuSince >= ((name = "party" || name = "raidparty" || name = "mods") ? 12000 : 3000))
                    return "menu"
            } else {
                menuSince := 0
            }
            if LoadingShowing() {
                if !loadSince
                    loadSince := A_TickCount
                if (A_TickCount - loadSince >= 45000)
                    return "frozen"
            } else {
                loadSince := 0
            }
        }
        if (A_TickCount >= deadline)
            return "timeout"
        Sleep 100
    }
}

; ---- auto stop ----
StopTick() {
    m := ClockMin(STOP_AT)
    if (!STOP_AT_ON || m < 0)
        return 0
    d := m * 60 - (A_Hour * 3600 + A_Min * 60 + A_Sec)
    if (d <= 0)
        d += 86400              ; that time already passed today - use tomorrow
    return A_TickCount + d * 1000
}

AutoStopDue() {
    if (STOP_AFTER_GAMES > 0 && G.runGames >= STOP_AFTER_GAMES)
        return "played " G.runGames " games"
    if (G.stopTick && A_TickCount >= G.stopTick)
        return "it's " Clock12(ClockMin(STOP_AT))
    return ""
}

AutoStopText() {
    parts := []
    if (STOP_AFTER_GAMES > 0)
        parts.Push(Lng("after {1} games", STOP_AFTER_GAMES) (G.running ? " " Lng("({1} left)", Max(STOP_AFTER_GAMES - G.runGames, 0)) : ""))
    if (STOP_AT_ON && ClockMin(STOP_AT) >= 0)
        parts.Push(Lng("at {1}", Clock12(ClockMin(STOP_AT))))
    if !parts.Length
        return Lng("Auto stop off")
    return parts.Length > 1 ? Lng("Stops {1} or {2}", parts[1], parts[2]) : Lng("Stops {1}", parts[1])
}

; "8:00 AM", "8:00pm", "20:00" -> minutes after midnight, or -1
ClockMin(t) {
    if !RegExMatch(Trim(t), "i)^(\d{1,2}):(\d{2})\s*(?:([ap])\.?m?\.?)?$", &m)
        return -1
    h := Integer(m[1]), mi := Integer(m[2])
    if (m[3] != "") {
        if (h < 1 || h > 12)
            return -1
        h := Mod(h, 12) + (m[3] = "p" ? 12 : 0)
    }
    return (h > 23 || mi > 59) ? -1 : h * 60 + mi
}
Clock12(min) => Format("{}:{:02} {}", Mod(min // 60 + 11, 12) + 1, Mod(min, 60), min >= 720 ? "PM" : "AM")
Clock24(min) => Format("{:02}:{:02}", min // 60, Mod(min, 60))

WaitForResultsOvertime(deadline) {
    list := IsRaid() ? RAID_OVERTIME_KEYS : OVERTIME_KEYS
    keys := list = "" ? [] : StrSplit(list, ",", " ")
    i := 0
    lastKey := 0, lastChestLook := 0
    loop {
        if G.stop
            return "stop"
        if IsHeld()
            deadline += PauseHold()
        if (Detect().state = "results")
            return "results"
        if (IsRaid() && A_TickCount - lastChestLook >= 1000) {
            lastChestLook := A_TickCount
            if ChestsShowing() {
                r := HandleChests()
                if (r != "done")
                    return r
                deadline := Max(deadline, A_TickCount + 30000)   ; FINISH pressed: results come next
            }
        }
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
    healLooked := false
    loop 12 {
        if G.stop
            return false
        s := Detect()                      ; where the panel is right now (RES_DY)
        if (!healLooked && s.results && s.dy < 0) {
            ; the panel got pushed up = a HEAL button just appeared under it: heal before Retry
            healLooked := true
            HealInjuries()
            s := Detect()
        }
        ActivateRoblox()
        OVPass()
        MoveTo(RETRY_X - 8, RETRY_Y + RES_DY, 0)
        Sleep 50
        MoveTo(RETRY_X, RETRY_Y + RES_DY, 0)
        Sleep 50
        Send("{LButton down}")
        Sleep 60
        Send("{LButton up}")
        OVPass()
        Sleep 400
        s := Detect()
        if (!s.results || s.retry < 0.3)   ; panel gone, or Retry turned into green "STARTING"
            return true
    }
    return false
}

; Paused with F6, or the settings window has focus (so keys never go into it).
IsHeld() => G.paused || SettingsActive()
SettingsActive() => SGWin() && WinActive("ahk_id " SG.Hwnd)

PauseHold() {
    ReleaseAll()
    prev := G.state
    t0 := A_TickCount
    while (IsHeld() && !G.stop) {
        Status(G.paused ? "Paused - " K("pause") " to resume" : "Paused while settings are open")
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

; ---------------------------- LANGUAGE --------------------------------------
; Words on the panel and the box. English is written in the code; AOTR-Lang.ahk has the other
; languages (TR[code][english] = translation). Anything not translated stays English.
; Game words (modifier names, rewards, OUTSKIRTS, FEMALE TITAN ...) stay as the game shows them.

; The language in use: the one picked, or Windows' own language for "auto".
CurLang() {
    if (LANG != "auto")
        return LANG
    prim := Integer("0x" A_Language) & 0x3FF        ; primary language of Windows
    return prim = 0x64 ? "fil" : prim = 0x0A ? "es" : prim = 0x16 ? "pt" : prim = 0x21 ? "id"
        : prim = 0x0C ? "fr" : prim = 0x01 ? "ar" : "en"
}

; Translate a piece of text. {1} {2} ... in it are filled with args.
Lng(text, args*) {
    lang := CurLang()
    if (lang != "en" && TR.Has(lang) && TR[lang].Has(text))
        text := TR[lang][text]
    return args.Length ? Format(text, args*) : text
}

; Translate what the macro is doing (the status line). Fixed sentences are looked up as they are;
; the ones with a number / key / name in them go through TR_RULES (regex -> sentence with {1} ...).
TS(text) {
    lang := CurLang()
    if (lang = "en" || !TR.Has(lang))
        return text
    if TR[lang].Has(text)
        return TR[lang][text]
    if RegExMatch(text, "^Rejoin: (.*)$", &m)
        return TR[lang].Get("Rejoin:", "Rejoin:") " " TS(m[1])
    if RegExMatch(text, "^Paused - (.*)$", &m) && !RegExMatch(text, "^Paused - \S+ to resume$")
        return TR[lang].Get("Paused -", "Paused -") " " TS(m[1])
    for rule in TR_RULES {
        if RegExMatch(text, rule[1], &m) {
            args := []
            loop m.Count
                args.Push(m[A_Index])
            return Format(TR[lang].Get(rule[2], rule[2]), args*)
        }
    }
    return text
}

; ---------------------------- RAIDS -----------------------------------------
; A raid recording is split at its bursts of E presses (the cutscenes). Between two bursts is a
; round. Each round plays until its cutscene starts (the ability bar disappears), then E is
; pressed until the bar comes back, then the next round starts - so a slow round never gets E
; pressed into it. A round whose recording runs out first is played again.

IsRaid() => (IsSet(G) && G.running ? G.mode : GAME_MODE) = "raid"
GameLimitMs() => IsRaid() ? RAID_TIMEOUT_MS : MISSION_TIMEOUT_MS
RaidName() {
    SplitPath(RAID_FILE, &name)
    return name
}

TapKey(key) {
    if DRY_RUN {                           ; tests: no input - --raidsim notes when keys would go in
        if (IsSet(SIM) && SIM.HasOwnProp("keys") && key != RAID_SKIP_KEY)
            SIM.keys.Push([A_TickCount - SIM.t0, key])
        return
    }
    if !WinActive("ahk_exe RobloxPlayerBeta.exe")
        G.tapOff := (G.HasOwnProp("tapOff") ? G.tapOff : 0) + 1
    Send("{" key " down}")
    Sleep 50
    Send("{" key " up}")
}

; {ev, cuts: [{first, last, n}], rounds: [{from, to}], tail: {from, to} or ""}
LoadRaid(file) {
    ev := LoadRecording(file)
    rd := RaidInfo(ev)
    rd.custom := RaidCustom(file) || RaidSet().HasOwnProp("asis")
    if rd.custom {
        ; played exactly as recorded. Joining, the intro cutscene, chests and Retry are Duck's job, so it
        ; starts at the first key after the intro's skip presses (or the first key at all if there are none)
        ; - the lobby clicks before that are left out
        after := rd.cuts.Length && rd.cuts[1].first <= RaidFirstKey(ev, 0) + 1 ? rd.cuts[1].last + 1 : 0
        rd.start := RaidFirstKey(ev, after)
        if (rd.start < 0)
            throw Error(file " has no key presses in it.")
        return rd
    }
    if !rd.rounds.Length
        throw Error(file " has no cutscenes in it. Record the raid pressing " StrUpper(RAID_SKIP_KEY)
            . " a few times at every cutscene, so the macro knows where each round ends.")
    return rd
}

RaidInfo(ev) {
    cuts := []
    run := ""
    for e in ev {
        if (e.type != "KEY_DOWN")
            continue
        if (e.data = RAID_SKIP_KEY) {
            if (IsObject(run) && e.t - run.last <= 1500) {
                run.last := e.t
                run.n++
            } else {
                if (IsObject(run) && run.n >= 4)
                    cuts.Push(run)
                run := {first: e.t, last: e.t, n: 1}
            }
        } else {
            if (IsObject(run) && run.n >= 4)
                cuts.Push(run)
            run := ""
        }
    }
    if (IsObject(run) && run.n >= 4)
        cuts.Push(run)
    ; a burst of E that goes on being mashed right after (with other keys) is part of the fight, not a
    ; cutscene - people who use E in their combo would get a "round" that's only a few seconds long
    real := []
    for c in cuts
        if (RaidKeyCount(ev, RAID_SKIP_KEY, c.last + 1, c.last + 3000) < 4)
            real.Push(c)
    cuts := real
    rounds := []
    loop cuts.Length - 1 {
        a := cuts[A_Index], b := cuts[A_Index + 1]
        first := RaidFirstAction(ev, a.last + 1, b.first - 1)
        if (first >= 0)
            rounds.Push({from: Max(a.last + 1, first - 300), to: b.first - 1})
    }
    tail := ""
    if cuts.Length {
        last := cuts[cuts.Length].last
        first := RaidFirstAction(ev, last + 1, ev[ev.Length].t)
        if (first >= 0)
            tail := {from: Max(last + 1, first - 300), to: ev[ev.Length].t}
    }
    return {ev: ev, cuts: cuts, rounds: rounds, tail: tail}
}

; Time of the first keyboard key (not a click) from fromMs on, or -1.
RaidFirstKey(ev, fromMs) {
    for e in ev
        if (e.t >= fromMs && e.type = "KEY_DOWN")
            return e.t
    return -1
}

; Someone else's raid recording: play it start to end as it is - their keys, their timing, their
; binds. Duck only adds what isn't in it: skipping cutscenes (presses the skip key while the SKIP box
; shows), the chests, and Retry / rejoin after. If it ends before the raid does, the Extra keys
; (Raids page) take over, like for missions.
PlayCustomRaid(rd) {
    global CHEST_WATCH, SKIP_WATCH
    Status("Raid - playing your recording")
    LogLine(Format("raid: custom recording, played as it is from {:.1f} s to {:.1f} s", rd.start / 1000, rd.ev[rd.ev.Length].t / 1000))
    CHEST_WATCH := true, SKIP_WATCH := true
    r := PlayTimeline(rd.ev, rd.start, 1e12, rd.start, NowMs(), true)
    CHEST_WATCH := false, SKIP_WATCH := false
    if (r = "chests")
        return HandleChests()
    return r
}

; How many times key k went down between two times.
RaidKeyCount(ev, k, fromMs, toMs) {
    n := 0
    for e in ev
        if (e.t >= fromMs && e.t <= toMs && e.type = "KEY_DOWN" && e.data = k)
            n++
    return n
}

; Someone else's raid recording (not the one Duck came with).
RaidCustom(file := RAID_FILE) => RecPath(file) != RecPath(RAID_FILE_DEFAULT)

; Time of the first key / click between two times, or -1.
RaidFirstAction(ev, fromMs, toMs) {
    for e in ev
        if (e.t >= fromMs && e.t <= toMs && (e.type = "KEY_DOWN" || e.type = "MOUSE_DOWN"))
            return e.t
    return -1
}

; Play the whole raid. Returns "done", "results", "timeout", "crash" or "stop".
PlayRaid(rd) {
    SKILLW.ref := Map(), SKILLW.hold := Map()   ; learn each skill slot's "ready" look afresh every raid
    if rd.custom
        return PlayCustomRaid(rd)
    n := rd.rounds.Length
    i := 1
    roundAt := A_TickCount
    again := false                    ; the same round once more, with no real cutscene between
    while (i <= n) {
        seg := rd.rounds[i]
        wait := RoundWaitMs(i)
        Status("Raid round " i " of " n (wait > 0 ? Format(" - waiting {:g} s first", wait / 1000) : ""))
        if (wait > 0)
            LogLine(Format("raid: round {} - waiting {:g} s before its first key", i, wait / 1000))
        else if (wait < 0)
            LogLine(Format("raid: round {} - skipping the first {:g} s of its recording", i, -wait / 1000))
        rs := RoundSkills(i)
        loop {
            if IsObject(rs) {
                ; skills by what's ready - optionally after playing the recording up to a key ("5 > 2")
                r := "done"
                if (rs.after != "") {
                    upto := LastKeyTime(rd.ev, seg.from, seg.to, rs.after)
                    if (upto >= 0)
                        r := PlayRound(rd.ev, seg.from, upto, wait, again)
                }
                if (r = "done")
                    r := PlaySkillRound(rs.prio, rs.after = "" ? wait : 0, i, rs.after = "5")
                break
            }
            r := PlayRound(rd.ev, seg.from, seg.to, A_Index = 1 ? wait : 0, again || A_Index > 1)
            if (r != "done")
                break
            if !RoundReplays(i) {
                ; this round's keys are done and it mustn't repeat: press nothing, wait for the cutscene
                LogLine("raid: round " i " keys done - waiting for its cutscene (no repeat)")
                Status("Raid round " i " of " n " - waiting for the cutscene")
                r := WaitRoundCut()
                break
            }
            ; the recording for this round ran out but the round isn't over: play it again
            LogLine("raid: round " i " recording ran out - playing it again")
            Status("Raid round " i " of " n " - playing it again")
        }
        if (r != "cut")
            return r
        early := A_TickCount - roundAt < RAID_EARLY_MS
        LogLine(Format("raid: {} after {:.1f} s - cutscene", early ? "ability bar hid early in round " i : "round " i " done"
            , (A_TickCount - roundAt) / 1000))
        RaidShot("round" i (early ? "-early" : "-end"))
        if !early
            i++
        Status("Cutscene - pressing " StrUpper(RAID_SKIP_KEY))
        r := SkipCutscene()
        if (r = "chests")
            return HandleChests()
        if (r != "hud")
            return r
        ; bar gone early with no SKIP box = it only flickered, no cutscene: the round goes on as it was
        again := early && !CUT_SKIP_SEEN
        RaidShot("round" Min(i, n) "-start")
        roundAt := A_TickCount
    }
    if IsObject(rd.tail) {
        Status("Raid done - finishing up")
        global CHEST_WATCH := true        ; the recorded end clicks stop as soon as the chests show
        r := PlayTimeline(rd.ev, rd.tail.from, rd.tail.to, rd.tail.from, NowMs(), true)
        CHEST_WATCH := false
        if (r = "chests")
            return HandleChests()
        if (r != "done")
            return r
    }
    return "done"
}

; ---- skills by what's ready (raids) --------------------------------------------
; The skill bar: 5 slots, 90 px apart, slot 1 at x 740 (1920x1080). A skill on cooldown is shown
; darkened (2.5-4x darker) with the seconds left on it; a ready one is bright. Each icon has its own
; brightness, so each slot's brightest reading = its "ready" level, and ready = at least 70% of it.
SkillBright(n) {
    x0 := 740 + (n - 1) * 90 + 6, sum := 0, cnt := 0
    y := 954
    while (y <= 1008) {
        x := x0
        while (x <= x0 + 70) {
            c := Cap.Pixel(x, y)
            sum += ((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF), cnt += 3
            x += 3
        }
        y += 3
    }
    return sum / cnt
}

; Titan form on the skill bar: slots 4 and 5 are empty (dark), and slot 1 or 3 shows a lit skill.
TitanForm() => SkillBright(4) < 30 && SkillBright(5) < 30 && (SkillBright(1) >= 35 || SkillBright(3) >= 35)

; Is the skill bar itself lit - some OTHER slot than n bright? (When everything goes dark at once
; it's the shift / a cutscene, not a skill being used.)
BarLit(n) {
    loop 3
        if (A_Index != n && SkillBright(A_Index) >= 35)
            return true
    return false
}

; Is skill n (1-5) ready on the last picture? held = also honour "not ready until" after a press
; that changed nothing.
SkillReady(n, held := true) {
    b := SkillBright(n)
    ref := SKILLW.ref.Get(n, 0)
    if (b > ref)
        SKILLW.ref[n] := ref := b
    if (held && A_TickCount < SKILLW.hold.Get(n, 0))
        return false
    return b >= 26 && b >= ref * 0.7
}

; Round i's skill list from RAID_SKILLS: {after: "5" or "", prio: [{k: "2", ms: 0}, {k: "1", ms: 5000} ...]},
; or "" = none. "1@5" = key 1, but only from 5 s into the round. "2@1:15" = key 2, but only from 1:15 on
; the raid clock (G.hudAt = round 1 started; .clock in ms).
RoundSkills(i) {
    parts := StrSplit(RAID_SKILLS, "|")
    if (i > parts.Length || Trim(parts[i]) = "")
        return ""
    p := Trim(parts[i]), after := ""
    if InStr(p, ">") {
        after := Trim(SubStr(p, 1, InStr(p, ">") - 1))
        p := SubStr(p, InStr(p, ">") + 1)
    }
    prio := []
    for item in StrSplit(p, ",", " `t")
        if RegExMatch(item, "^([1-5])\s*(!?)\s*(?:@\s*(?:(\d+):(\d\d)|([\d.]+)))?\s*(!?)$", &im)
            prio.Push({k: im[1], ms: im[5] != "" ? Round(im[5] * 1000) : 0
                , clock: im[3] != "" ? (im[3] * 60 + im[4]) * 1000 : 0, once: im[2] = "!" || im[6] = "!"})
    return prio.Length ? {after: after, prio: prio} : ""
}

; When the last press of key k ends in the recording between fromMs and toMs (-1 if none).
LastKeyTime(ev, fromMs, toMs, k) {
    last := -1
    for e in ev
        if (e.t >= fromMs && e.t <= toMs && e.data = k && (e.type = "KEY_DOWN" || e.type = "KEY_UP"))
            last := e.t
    return last
}

; Play a round by skills: every ~120 ms press the first skill in prio that's ready, until the
; round's cutscene. A press that doesn't darken its slot within 0.7 s = the game didn't take it,
; so that skill counts as not ready for 2 s (the next one in the list gets its turn).
; waitMs: wait this long first. Returns "cut", "results", "timeout", "crash" or "stop".
PlaySkillRound(prio, waitMs := 0, roundNo := 0, waitTitan := false) {
    startAt := A_TickCount + waitMs
    titanSince := 0, titanWaitEnd := waitTitan ? A_TickCount + 25000 : 0
    hiddenSince := 0, lastSkipLook := 0, lastCrash := A_TickCount
    pressedAt := Map(), checked := Map(), counts := Map(), used := Map()   ; used: "once" keys that went dark
    names := ""
    for it in prio
        names .= (names = "" ? "" : " > ") it.k (it.once ? " (once)" : "") (it.ms ? Format(" (from {:g} s)", it.ms / 1000) : "")
            . (it.clock ? Format(" (if still going at {}:{:02})", it.clock // 60000, Mod(it.clock // 1000, 60)) : "")
    Status("Raid round " roundNo " - skills " names)
    LogLine("raid: round " roundNo " - pressing ready skills in this order: " names)
    G.tapOff := 0
    loop {
        if G.stop
            return SkillRoundDone(roundNo, counts, "stop")
        if IsHeld() {
            startAt += PauseHold()
            hiddenSince := 0
        }
        s := Detect()
        if (s.state = "results") {
            Sleep 150
            if (Detect().state = "results")
                return SkillRoundDone(roundNo, counts, "results")
        }
        if CutBlind(s) {
            hiddenSince := 0                  ; no picture: decide nothing, press nothing
        } else if (s.hud < 0.5) {
            if !hiddenSince
                hiddenSince := A_TickCount
            if (A_TickCount - hiddenSince >= RAID_CUT_MS)
                return SkillRoundDone(roundNo, counts, "cut")
            if (A_TickCount - lastSkipLook >= 300) {
                lastSkipLook := A_TickCount
                if SkipShowing()
                    return SkillRoundDone(roundNo, counts, "cut")
            }
        } else {
            hiddenSince := 0
            if titanWaitEnd {
                ; after the shift (5): press nothing until titan form shows - slots 4 and 5 empty and
                ; slot 1 or 3 lit - for a full second. During the shift itself the skills don't work.
                if TitanForm() {
                    if !titanSince
                        titanSince := A_TickCount
                    else if (A_TickCount - titanSince >= 1000) {
                        LogLine("raid: round " roundNo " - titan form is on, now the skills")
                        RaidShot("round" roundNo "-titan")
                        titanWaitEnd := 0, startAt := A_TickCount
                    }
                } else
                    titanSince := 0
                if (titanWaitEnd && A_TickCount >= titanWaitEnd) {
                    LogLine("raid: round " roundNo " - didn't see titan form in 25 s, pressing the skills anyway")
                    RaidShot("round" roundNo "-no-titan")
                    titanWaitEnd := 0, startAt := A_TickCount
                }
            }
            if (!titanWaitEnd && A_TickCount >= startAt) {
                ; a "once" key that has gone dark at ANY moment after its press is used up for this
                ; round - even if the game starts its cooldown late, and even when it lights up again
                for it in prio
                    if (it.once && pressedAt.Has(it.k) && !used.Has(it.k) && !SkillReady(Integer(it.k), false)
                        && BarLit(Integer(it.k)))         ; not the whole bar dimming (shift, cutscene)
                        used[it.k] := true
                ; did the last presses take? (a used skill goes dark)
                for k, t in pressedAt
                    if (!checked.Has(k) && A_TickCount - t >= 700) {
                        checked[k] := true
                        if SkillReady(Integer(k), false)
                            SKILLW.hold[Integer(k)] := A_TickCount + 2000
                        else if (!used.Has(k) && BarLit(Integer(k)))
                            used[k] := true           ; it went dark (and the rest of the bar didn't): the press took
                    }
                for it in prio {
                    k := it.k
                    if (A_TickCount < startAt + it.ms)  ; this key only from N s into the round
                        continue
                    if (it.clock && (!G.hudAt || A_TickCount - G.hudAt < it.clock))
                        continue                        ; this key only once the raid clock is past it (a slow round)
                    if (it.once && used.Has(k)) {     ; "2!": pressed and gone dark once - done this round
                        if !used[k] {
                            continue
                        }
                        LogLine("raid: round " roundNo " - " k " was used once, not pressing it again this round")
                        used[k] := false                ; (logged once)
                        continue
                    }
                    ; (a key waits 0.7 s after its press: by then a skill that fired is on cooldown,
                    ;  and one that didn't has been put on hold above)
                    if (SkillReady(Integer(k)) && A_TickCount - pressedAt.Get(k, 0) >= 700) {
                        if (it.clock && !counts.Has(k))
                            LogLine(Format("raid: round {} still going at {} on the raid clock - pressing {}"
                                , roundNo, FmtTime(A_TickCount - G.hudAt), k))
                        TapKey(k)
                        pressedAt[k] := A_TickCount
                        if checked.Has(k)
                            checked.Delete(k)
                        counts[k] := counts.Get(k, 0) + 1
                        break
                    }
                }
            }
        }
        if (G.hudAt && A_TickCount - G.hudAt > GameLimitMs())
            return SkillRoundDone(roundNo, counts, "timeout")
        if (A_TickCount - lastCrash >= 1000) {
            lastCrash := A_TickCount
            if Crashed()
                return SkillRoundDone(roundNo, counts, "crash")
        }
        Sleep 120
    }
}

SkillRoundDone(roundNo, counts, r) {
    line := ""
    for k, n in counts
        line .= (line = "" ? "" : ", ") k " x" n
    off := G.HasOwnProp("tapOff") ? G.tapOff : 0
    G.tapOff := 0
    LogLine("raid: round " roundNo " skills pressed: " (line = "" ? "none" : line) " -> " r
        . (off ? " · " off " KEY PRESSES WENT IN WHILE ROBLOX WASN'T IN FRONT" : ""))
    return r
}

; Should raid round i play its keys again when they run out? (RAID_REPLAY "0, 1, 1"; missing = yes)
RoundReplays(i) {
    parts := StrSplit(RAID_REPLAY, ",", " `t")
    return !(i <= parts.Length && parts[i] = "0")
}

; A round whose keys are all played and that mustn't repeat: press nothing, just wait for its
; cutscene (ability bar gone, or the SKIP box). Returns "cut", "results", "timeout", "crash" or "stop".
WaitRoundCut() {
    hiddenSince := 0, lastSkipLook := 0, lastCrash := A_TickCount
    loop {
        if G.stop
            return "stop"
        if IsHeld() {
            PauseHold()
            hiddenSince := 0
        }
        s := Detect()
        if (s.state = "results") {
            Sleep 150
            if (Detect().state = "results")
                return "results"
        }
        if CutBlind(s) {
            hiddenSince := 0                  ; no picture: wait for one
        } else if (s.hud < 0.5) {
            if !hiddenSince
                hiddenSince := A_TickCount
            if (A_TickCount - hiddenSince >= RAID_CUT_MS)
                return "cut"
            if (A_TickCount - lastSkipLook >= 300) {
                lastSkipLook := A_TickCount
                if SkipShowing()
                    return "cut"
            }
        } else
            hiddenSince := 0
        if (G.hudAt && A_TickCount - G.hudAt > GameLimitMs())
            return "timeout"
        if (A_TickCount - lastCrash >= 1000) {
            lastCrash := A_TickCount
            if Crashed()
                return "crash"
        }
        Sleep 150
    }
}

; How long to wait when raid round i starts, from RAID_ROUND_WAIT ("0, 5, 0" = 5 s before round 2).
RoundWaitMs(i) {
    parts := StrSplit(RAID_ROUND_WAIT, ",", " `t")
    if (i > parts.Length || !IsNumber(parts[i]))
        return 0
    return Max(-1000, Round(parts[i] * 1000))     ; minus (up to -1 s) = skip the round's quiet start
}

; Play one round until its cutscene. Returns "cut", "done" (recording ran out first), "results",
; "timeout", "crash" or "stop". waitMs: start the round's keys this much later (RAID_ROUND_WAIT);
; while waiting it still watches for the results, a cutscene, pause and stop.
PlayRoundRun(ev, fromMs, toMs, waitMs := 0, again := false) {
    startQpc := NowMs() + waitMs
    shift0 := G.pauseShift
    lastCheck := 0, lastCrash := A_TickCount, hiddenSince := 0, lastSkipLook := 0
    ; Played again with no cutscene between, shift lock is still on from the time before (a cutscene
    ; turns it off - that's why the round presses it). Its key would turn it OFF, and the round's mouse
    ; moves (recorded before shift lock went on) would swing the camera - both are left out.
    lockOn := false
    if again
        for e in ev
            if (e.t >= fromMs && e.t <= toMs && e.type = "KEY_DOWN" && IsLockKey(e.data)) {
                lockOn := true
                LogLine("raid: same round again - shift lock is still on, so its " e.data " and mouse moves are left out")
                break
            }
    for e in ev {
        if (e.t < fromMs)
            continue
        if (e.t > toMs)
            break
        if (lockOn && (e.type = "MOVE" || ((e.type = "KEY_DOWN" || e.type = "KEY_UP") && IsLockKey(e.data))))
            continue
        loop {
            if G.stop {
                ReleaseAll()
                return "stop"
            }
            if IsHeld() {
                PauseHold()
                hiddenSince := 0
            }
            now := NowMs()
            if (now - lastCheck >= 150) {
                lastCheck := now
                s := Detect()
                if (s.state = "results") {
                    Sleep 150                 ; make sure: look once more
                    if (Detect().state = "results") {
                        ReleaseAll()
                        return "results"
                    }
                }
                if CutBlind(s) {
                    hiddenSince := 0          ; no picture: not a cutscene, keep playing
                } else if (s.hud < 0.5) {
                    if !hiddenSince
                        hiddenSince := A_TickCount
                    ; the SKIP box = surely a cutscene; without it, wait RAID_CUT_MS to be sure
                    if (A_TickCount - hiddenSince >= RAID_CUT_MS || (now - lastSkipLook >= 300 && (lastSkipLook := now) && SkipShowing())) {
                        ReleaseAll()
                        return "cut"
                    }
                } else
                    hiddenSince := 0
                if (G.hudAt && A_TickCount - G.hudAt > GameLimitMs()) {
                    ReleaseAll()
                    return "timeout"
                }
                if (A_TickCount - lastCrash >= 1000) {
                    lastCrash := A_TickCount
                    if Crashed() {
                        ReleaseAll()
                        return "crash"
                    }
                }
                now := NowMs()
            }
            rem := startQpc + (e.t - fromMs) + (G.pauseShift - shift0) - now
            if rem <= 0 {
                if (-rem > KS.late && (e.type = "KEY_DOWN" || e.type = "MOUSE_DOWN"))
                    KS.late := -rem
                break
            }
            Sleep(rem > 25 ? Min(rem - 8, 40) : 1)
        }
        DoEvent(e)
    }
    ReleaseAll()
    return "done"
}

; Cutscene: press the skip key while the ability bar is gone or the SKIP box shows, until the bar
; is back (and no SKIP box) for a moment. Returns "hud", "chests", "results", "timeout", "crash" or "stop".
SkipCutscene() {
    global CUT_SKIP_SEEN := false
    seenSince := 0, lastTap := 0, lastCrash := A_TickCount, skipSeen := false, lastChestLook := 0
    loop {
        if G.stop
            return "stop"
        if IsHeld() {
            PauseHold()
            seenSince := 0
        }
        s := Detect()
        if s.blind {                      ; no picture: press nothing until there's one again
            seenSince := 0
            if (G.hudAt && A_TickCount - G.hudAt > GameLimitMs())
                return "timeout"
            Sleep 120
            continue
        }
        if (s.state = "results") {
            Sleep 150
            if (Detect().state = "results")
                return "results"
        }
        skip := SkipShowing()
        if (!skip && A_TickCount - lastChestLook >= 500) {
            lastChestLook := A_TickCount
            if ChestsShowing()
                return "chests"           ; raid over: the chest screen (no ability bar here)
        }
        if (skip && !skipSeen) {
            skipSeen := CUT_SKIP_SEEN := true
            LogLine("raid: SKIP box seen - pressing " StrUpper(RAID_SKIP_KEY))
        }
        if (s.hud >= 0.5 && !skip) {
            if !seenSince
                seenSince := A_TickCount
            else if (A_TickCount - seenSince >= (IsRaid() && RaidSet().HasOwnProp("back") ? RaidSet().back : RAID_BACK_MS))
                return "hud"
        } else {
            seenSince := 0
            if (A_TickCount - lastTap >= 140) {
                TapKey(RAID_SKIP_KEY)
                lastTap := A_TickCount
            }
        }
        if (G.hudAt && A_TickCount - G.hudAt > GameLimitMs())
            return "timeout"
        if (A_TickCount - lastCrash >= 1000) {
            lastCrash := A_TickCount
            if Crashed()
                return "crash"
        }
        Sleep 40
    }
}

; Picture of the screen at a round change: debug\raid\<name>.png (overwritten every raid).
RaidShot(name) {
    try {
        DirCreate(LOG_DIR "\raid")
        Cap.SavePng(LOG_DIR "\raid\" name ".png")
    }
}

; ---------------------------- RECORDINGS ------------------------------------
RecPath(file) => RegExMatch(file, "^[A-Za-z]:\\|^\\\\") ? file : A_ScriptDir "\" file

LoadRecording(file) {
    path := RecPath(file)
    if !HasFile(path)
        throw Error("Can't find " file " next to this script.")
    ev := []
    t := 0
    Loop Parse ReadTextFile(path), "`n" {
        parts := StrSplit(Trim(A_LoopField, " `t`r"), "|")
        if (parts.Length < 3 || !RegExMatch(parts[1], "^(MOVE|MOUSE_DOWN|MOUSE_UP|MOUSE_WHEEL|KEY_DOWN|KEY_UP)$"))
            continue
        t += Number(parts[2])
        ev.Push({t: t, type: parts[1], data: parts[3]})
    }
    if !ev.Length
        throw Error(file " has no events.")
    return ev
}


DoEvent(e) {
    if DRY_RUN {                           ; tests: no input - --raidsim notes when keys would go in
        if (IsSet(SIM) && SIM.HasOwnProp("keys") && (e.type = "KEY_DOWN" || e.type = "MOVE"))
            SIM.keys.Push([A_TickCount - SIM.t0, e.type = "MOVE" ? "(mouse move)" : e.data])
        if (e.type = "KEY_DOWN" || e.type = "MOUSE_DOWN") {   ; (the log's press count works in tests too)
            KS.n++
            if (KS.first.Length < 12)
                KS.first.Push(Format("{:.1f}s {}", (NowMs() - KS.t0) / 1000, e.data))
        }
        return
    }
    switch e.type {
        case "MOVE":
            OVPass()                           ; the box's buttons let replayed mouse input through
            xy := StrSplit(e.data, ",")
            MoveTo(Integer(xy[1]), Integer(xy[2]), 0)
        case "KEY_DOWN", "MOUSE_DOWN":
            KS.n++
            if !WinActive("ahk_exe RobloxPlayerBeta.exe")
                KS.off++
            if (KS.first.Length < 12)          ; the first presses, for the log (when, which key)
                KS.first.Push(Format("{:.1f}s {}", (NowMs() - KS.t0) / 1000, e.data))
            if (e.type = "MOUSE_DOWN")
                OVPass()
            Send("{" e.data " down}")
            Held[e.data] := true
        case "KEY_UP", "MOUSE_UP":
            if (e.type = "MOUSE_UP")
                OVPass()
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
    NoteRobloxExe()
    if (WinExist("ahk_exe RobloxPlayerBeta.exe") && !WinActive("ahk_exe RobloxPlayerBeta.exe"))
        WinActivate("ahk_exe RobloxPlayerBeta.exe")
}

FmtTime(ms) {
    s := ms // 1000
    if s >= 3600
        return Format("{}:{:02}:{:02}", s // 3600, Mod(s // 60, 60), Mod(s, 60))
    return Format("{:02}:{:02}", s // 60, Mod(s, 60))
}

Summary() => Format("Missions **{}** (wins {}, fails {}) | last mission {} | rejoins {} | run time {}`n{}"
    , G.missions, G.wins, G.fails, G.lastMission, G.rejoins, G.startTick ? FmtTime(A_TickCount - G.startTick) : "--:--"
    , RewardsText(true))

; Send a Discord message as a card. img = picture to attach (only when pictures are on).
; kind: "update", "start", "stop", "warn" (orange) or "bad" (red). stats = add games + rewards.
Notify(msg, img := "", kind := "update", stats := false) {
    if (WEBHOOK = "")
        return
    img := WEBHOOK_PICTURE ? img : ""
    SendWebhook(WEBHOOK, "", img, DiscordCard(kind, msg, img != "" && FileExist(img), stats))
}

; The card: a title, the message, then (with stats) the farm numbers and the rewards table.
DiscordCard(kind, msg, hasImg, stats) {
    static titles := Map("update", "Farm update", "start", "Farm started", "stop", "Farm stopped"
                       , "warn", "Heads up", "bad", "Problem - needs a look", "test", "Test message", "remote", APP_NAME)
    static colors := Map("update", 0x5ED3B3, "start", 0x6FCF7F, "stop", 0x8A8F98, "warn", 0xE0A43A
                       , "bad", 0xE5604D, "test", 0x5ED3B3, "remote", 0x5ED3B3)
    j := '{"title":"' JsonEsc(titles.Has(kind) ? titles[kind] : APP_NAME) '"'
    j .= ',"color":' (colors.Has(kind) ? colors[kind] : 0x5ED3B3)
    ; date + time lines. Discord shows <t:...> in each reader's own time zone and date format.
    now := DateDiff(A_NowUTC, "19700101000000", "Seconds")
    when := "**Time:** <t:" now ":F>"
    if (G.startTick && (stats || kind = "stop"))
        when .= "`n**Started:** <t:" (now - (A_TickCount - G.startTick) // 1000) ":F>"
    desc := msg (DShow("times") ? (msg != "" ? "`n`n" : "") when : "")
    if (desc != "")                       ; (Discord refuses an empty description)
        j .= ',"description":"' JsonEsc(desc) '"'
    if stats {
        run := G.startTick ? (A_TickCount - G.startTick) : 0
        perHour := run > 60000 ? Round(G.runGames * 3600000 / run, 1) : "-"
        f := []
        ri := RecInfo(), mods := ""
        for m in ModList()
            mods .= (mods = "" ? "" : ", ") StrTitle(m)
        rate := G.missions ? Round(G.wins * 100 / G.missions) "%" : "-"
        ; each part only if it's ticked (Discord page > What updates show)
        add := (k, x*) => DShow(k) ? f.Push(x) : 0
        add("farming", 'Farming', IsRaid() ? "Raids · " RaidTitle() " · " StrTitle(RAID_DIFF) : "Missions · Outskirts · " MissionBuildName(), true)
        add("recording", 'Recording', (ri.custom ? "Custom" : "Original") " · " ri.name, true)
        add("modifiers", 'Modifiers', mods = "" ? "none" : mods, true)
        add("games", 'Games', G.missions " (" G.wins " won, " G.fails " lost) · " rate, true)
        add("runtime", 'Run time', run ? FmtTime(run) : "--:--", true)
        add("perhour", 'Games / hour', perHour, true)
        ; Macro timer = Duck's own clock for the last game (start of the fight to the results, chests
        ; included); Raid/Mission completed = the TIME TAKEN the game itself shows on the results.
        add("macrotimer", 'Macro timer', G.lastMission, true)
        add("average", 'Average / fastest', G.timedGames ? FmtTime(G.sumMs // G.timedGames) " / " FmtTime(G.bestMs) : "-", true)
        add("completed", IsRaid() ? 'Raid completed' : 'Mission completed', G.lastTaken, true)
        add("rejoins", 'Rejoins', G.rejoins (REJOIN_EVERY > 0 ? " (next in " Max(REJOIN_EVERY - G.sinceRejoin, 0) ")" : " (off)"), true)
        add("server", 'Server', ServerText(), true)
        if PC_STATS
            f.Push(['PC', "``````text`n" PcText(PcRead()) "`n``````", false])
        if !DShow("rewards") {
        } else if IsRaid() {              ; raids: Gold on its own line, then each group as a column
            for x in RaidRewardFields()
                f.Push(x)
        } else
            f.Push(['Rewards since Start', "``````text`n" RewardsTable() "`n``````", false])
        j .= ',"fields":['
        for i, x in f
            j .= (i > 1 ? "," : "") '{"name":"' JsonEsc(x[1]) '","value":"' JsonEsc(String(x[2])) '","inline":' (x[3] ? "true" : "false") '}'
        j .= ']'
    }
    if hasImg
        j .= ',"image":{"url":"attachment://screen.jpg"}'
    j .= ',"footer":{"text":"' JsonEsc(APP_NAME " - keys + mouse only") '"}'
    j .= ',"timestamp":"' FormatTime(A_NowUTC, "yyyy-MM-ddTHH:mm:ss") 'Z"}'
    return j
}

; ------------------------- PC STATS -----------------------------------------
; Only reads numbers Windows already shows (like Task Manager). Nothing is installed.
; GPU: nvidia-smi (comes with the NVIDIA driver). CPU temperature: Windows doesn't give it out,
; so it's read from LibreHardwareMonitor / OpenHardwareMonitor when one of them is running.

; CPU use (%) since the last call. -1 the first time.
CpuUse() {
    static lastIdle := 0, lastTotal := 0
    idle := Buffer(8), kern := Buffer(8), user := Buffer(8)
    if !DllCall("GetSystemTimes", "Ptr", idle, "Ptr", kern, "Ptr", user)
        return -1
    i := NumGet(idle, "Int64"), t := NumGet(kern, "Int64") + NumGet(user, "Int64")
    use := (lastTotal && t > lastTotal) ? Round(100 * (1 - (i - lastIdle) / (t - lastTotal))) : -1
    lastIdle := i, lastTotal := t
    return use
}

MemInfo() {
    m := Buffer(64, 0)
    NumPut("UInt", 64, m)
    DllCall("GlobalMemoryStatusEx", "Ptr", m)
    return {load: NumGet(m, 4, "UInt"), total: NumGet(m, 8, "UInt64"), free: NumGet(m, 16, "UInt64")}
}


; NVIDIA GPU: {name, temp, use, memUsed, memTotal} or "" (no NVIDIA card / no reading).
GpuInfo() {
    exe := A_WinDir "\System32\nvidia-smi.exe"
    if !FileExist(exe)
        return ""
    tmp := A_Temp "\aotr-gpu.txt"
    try {
        try FileDelete(tmp)
        Run(A_ComSpec ' /c ""' exe '" --query-gpu=name,temperature.gpu,utilization.gpu,memory.used,memory.total --format=csv,noheader,nounits > "' tmp '""', , "Hide", &pid)
        if ProcessWaitClose(pid, 5) {           ; still running after 5 s (returns 0 once it closed)
            try ProcessClose(pid)
            return ""
        }
        parts := StrSplit(StrSplit(Trim(FileRead(tmp), " `r`n"), "`n")[1], ",", " `r")
        if (parts.Length >= 5 && IsNumber(parts[2]))
            return {name: Trim(RegExReplace(parts[1], "i)^NVIDIA |GeForce ")), temp: parts[2] + 0, use: IsNumber(parts[3]) ? parts[3] + 0 : -1
                  , memUsed: IsNumber(parts[4]) ? parts[4] + 0 : -1, memTotal: IsNumber(parts[5]) ? parts[5] + 0 : -1}
    }
    return ""
}

; CPU temperature (C), or -1. Tries, in order:
;   1. the laptop's own sensor (Lenovo Legion / LOQ GameZone) - only readable when the macro runs as admin
;   2. HWiNFO, when it's running with "Shared Memory Support" on
;   3. LibreHardwareMonitor / OpenHardwareMonitor, when running
CpuTemp() {
    t := LenovoCpuTemp()
    if (t <= 0)
        t := HwinfoCpuTemp()
    if (t > 0)
        return t
    for ns in ["root\LibreHardwareMonitor", "root\OpenHardwareMonitor"] {
        try {
            best := -1
            for x in ComObjGet("winmgmts:" ns).ExecQuery("SELECT Name, Value, Identifier FROM Sensor WHERE SensorType='Temperature'")
                if RegExMatch(x.Identifier, "i)cpu") && x.Value > best
                    best := x.Value
            if (best > 0)
                return Round(best)
        }
    }
    return -1
}

LenovoCpuTemp() {
    try {
        for o in ComObjGet("winmgmts:root\WMI").ExecQuery("SELECT * FROM LENOVO_GAMEZONE_DATA") {
            r := o.ExecMethod_("GetCPUTemp")
            for prop in r.Properties_
                if (prop.Name != "ReturnValue" && IsNumber(prop.Value) && prop.Value > 0 && prop.Value < 125)
                    return Round(prop.Value)
        }
    }
    return -1
}

; HWiNFO's shared memory: a list of readings (type 1 = temperature). Picks "CPU Package", else the
; hottest "Core" reading.
HwinfoCpuTemp(name := "Global\HWiNFO_SENS_SM2") {
    h := DllCall("OpenFileMappingW", "UInt", 4, "Int", 0, "Str", name, "Ptr")
    if !h
        return -1
    best := -1
    if (v := DllCall("MapViewOfFile", "Ptr", h, "UInt", 4, "UInt", 0, "UInt", 0, "UPtr", 0, "Ptr")) {
        try {
            if (NumGet(v, 0, "UInt") = 0x53695748) {          ; "HWiS"
                off := NumGet(v, 32, "UInt"), size := NumGet(v, 36, "UInt"), cnt := NumGet(v, 40, "UInt")
                core := -1
                loop Min(cnt, 4000) {
                    e := v + off + (A_Index - 1) * size
                    if (NumGet(e, 0, "UInt") != 1)
                        continue
                    label := StrGet(e + 12, 128, "UTF-8"), val := NumGet(e, 284, "Double")
                    if (val <= 0 || val >= 125)
                        continue
                    if RegExMatch(label, "i)^CPU Package|^CPU \(Tctl|^CPU Die") {
                        best := Round(val)
                        break
                    }
                    if (RegExMatch(label, "i)^Core( Max|\s*\d)") && val > core)
                        core := val
                }
                if (best < 0 && core > 0)
                    best := Round(core)
            }
        }
        DllCall("UnmapViewOfFile", "Ptr", v)
    }
    DllCall("CloseHandle", "Ptr", h)
    return best
}

; All of it, kept for 20 s so two messages in a row don't read twice.
PcRead() {
    static last := 0, pc := ""
    if (pc != "" && A_TickCount - last < 20000)
        return pc
    use := CpuUse()
    if (use < 0) {
        Sleep 300
        use := CpuUse()
    }
    ; (no "Roblox RAM" any more: reading it meant opening Roblox's process - 2026-11-26, user's choice)
    pc := {cpu: use, cpuTemp: CpuTemp(), gpu: GpuInfo(), mem: MemInfo()}
    last := A_TickCount
    return pc
}

; The PC stats as a small table (shown in a code block on Discord).
PcText(pc) {
    gb(b) => Format("{:.1f}", b / 1073741824)
    rows := []
    rows.Push(["CPU", (pc.cpu >= 0 ? pc.cpu "%" : "-") (pc.cpuTemp > 0 ? "   " pc.cpuTemp "°C" HotMark(pc.cpuTemp) : "")])
    if IsObject(pc.gpu)
        rows.Push(["GPU", (pc.gpu.use >= 0 ? pc.gpu.use "%   " : "") pc.gpu.temp "°C" HotMark(pc.gpu.temp)
            . (pc.gpu.memTotal > 0 ? "   VRAM " Format("{:.1f}/{:.1f} GB", pc.gpu.memUsed / 1024, pc.gpu.memTotal / 1024) : "")])
    rows.Push(["Memory", gb(pc.mem.total - pc.mem.free) " / " gb(pc.mem.total) " GB (" pc.mem.load "%)"])
    out := ""
    for r in rows
        out .= Format("{:-10} {}`n", r[1], r[2])
    return RTrim(out, "`n")
}

HotMark(t) => (HOT_C > 0 && t >= HOT_C) ? "  HOT" : ""

; Once a game: warn on Discord when the CPU or GPU is over the limit (at most every 30 min).
PcHotCheck() {
    static lastWarn := 0
    if (WEBHOOK = "" || HOT_C <= 0 || (lastWarn && A_TickCount - lastWarn < 1800000))
        return
    pc := PcRead()
    hot := []
    if (pc.cpuTemp >= HOT_C)
        hot.Push("the CPU is at **" pc.cpuTemp "°C**")
    if (IsObject(pc.gpu) && pc.gpu.temp >= HOT_C)
        hot.Push("the GPU is at **" pc.gpu.temp "°C**")
    if !hot.Length
        return
    lastWarn := A_TickCount
    msg := "Your PC is running hot: " (hot.Length > 1 ? hot[1] " and " hot[2] : hot[1]) " (your limit is " HOT_C "°C)."
        . " The macro keeps farming - check the fans or let it cool down."
    LogLine("hot: " (hot.Length > 1 ? hot[1] " and " hot[2] : hot[1]))
    Notify(msg, "", "warn")
}

; 1234567 -> "1,234,567"
Commas(n) {
    s := String(Round(n)), out := ""
    while (StrLen(s) > 3)
        out := "," SubStr(s, -3) out, s := SubStr(s, 1, StrLen(s) - 3)
    return s out
}

; The raid rewards for a Discord card: [[name, value, inline], ...]. Big bold Gold first, then one
; column per group (Perks, Vessels, Fragments / Cosmetics, Other), one item per line, numbers in bold -
; easier to read than the lined-up text block.
RaidRewardFields() {
    gold := G.rew["Gold"], gnote := ""
    if (G.rewSeen["Gold"] > G.rewRead["Gold"] && G.rewRead["Gold"] > 0) {
        gold := gold + gold / G.rewRead["Gold"] * (G.rewSeen["Gold"] - G.rewRead["Gold"])
        gnote := "  (~ read " G.rewRead["Gold"] "/" G.rewSeen["Gold"] " games)"
    }
    out := [["Rewards since Start", "Gold  **" Commas(Round(gold)) "**" gnote, false]]
    items := Map()                        ; group -> [[label, amount], ...]
    for grp in RaidGroups() {
        list := []
        if (grp[1] = "Perks")
            list := [["Epic", G.rew["Epic perks"]], ["Legendary", G.rew["Legendary perks"]], ["Mythical", G.rew["Mythical perks"]]]
        if (grp[1] = "Perks" && IsColossal())
            list.InsertAt(1, ["Rare", G.rew["Rare perks"]])
        for it in grp[2]
            if G.rew[it[1]]
                list.Push([it[2], G.rew[it[1]]])
        if (grp[1] = "Vessels" || grp[1] = "Cosmetics" || grp[1] = "Artifacts" || grp[1] = "Other")
            list := SortByAmount(list)    ; most first
        if (grp[1] = "Other" && G.rewOther)
            list.Push(["Unknown", G.rewOther])
        items[grp[1]] := list
    }
    blank := Chr(0x200B)                  ; an empty column keeps the 3-wide grid lined up
    ; row 1: Perks | Vessels | Fragments
    for name in ["Perks", "Vessels", "Fragments"]
        out.Push(items[name].Length ? [name, RewardLines(items[name]), true] : [blank, blank, true])
    ; row 2: Cosmetics (one column, most first) | Artifacts (Hoodies, Necklaces) | Other
    cos := items["Cosmetics"], art := items["Artifacts"], oth := items["Other"]
    if (cos.Length || art.Length || oth.Length) {
        out.Push(cos.Length ? ["Cosmetics", RewardLines(cos), true] : [blank, blank, true])
        out.Push(art.Length ? ["Artifacts", RewardLines(art), true] : [blank, blank, true])
        out.Push(oth.Length ? ["Other", RewardLines(oth), true] : [blank, blank, true])
    }
    return out
}

RewardLines(list) {
    s := ""
    for it in list
        s .= (s = "" ? "" : "`n") it[1] " **" Commas(it[2]) "**"
    return s
}

; [[label, amount], ...] sorted by amount, biggest first (stable).
SortByAmount(list) {
    out := []
    for it in list {
        i := out.Length
        while (i >= 1 && out[i][2] < it[2])
            i--
        out.InsertAt(i + 1, it)
    }
    return out
}

; The rewards as a small table, lined up (shown in a code block on Discord).
RewardsTable() {
    num(n) => Commas(n)
    gold := G.rew["Gold"], gnote := ""
    if (G.rewSeen["Gold"] > G.rewRead["Gold"] && G.rewRead["Gold"] > 0) {
        gold := gold + gold / G.rewRead["Gold"] * (G.rewSeen["Gold"] - G.rewRead["Gold"])
        gnote := "  (~ read " G.rewRead["Gold"] "/" G.rewSeen["Gold"] ")"
    }
    if IsRaid() {                         ; raids: a few short groups, so the message stays small
        out := Format("{:-10} {}`n", "Gold", num(gold) gnote)
        for grp in RaidGroups() {
            items := []
            for it in grp[2]
                if G.rew[it[1]]
                    items.Push(it[2] " " num(G.rew[it[1]]))
            if (grp[1] = "Other" && G.rewOther)
                items.Push("Unknown " G.rewOther)
            if (grp[1] = "Perks")         ; perks: always all three
                items := (IsColossal() ? ["Rare " G.rew["Rare perks"]] : [])
                , items.Push("Epic " G.rew["Epic perks"], "Legendary " G.rew["Legendary perks"], "Mythical " G.rew["Mythical perks"])
            if !items.Length
                continue
            line := Format("{:-10} ", grp[1])
            for i, t in items {
                if (i > 1 && StrLen(line) + 2 + StrLen(t) > 48)  ; wrap long groups under themselves
                    out .= line "`n", line := Format("{:-10} ", "")
                else if (i > 1)
                    line .= "  "
                line .= t
            }
            out .= line "`n"
        }
        return RTrim(out, "`n")
    }
    rows := [["Gold", num(gold) gnote]
           , ["Gems", num(G.rew["Gems"])]
           , ["Scrolls", num(G.rew["Scrolls"])]
           , ["Perks", "Epic " G.rew["Epic perks"] "  Legendary " G.rew["Legendary perks"] "  Mythical " G.rew["Mythical perks"]]
           , ["Serums", num(G.rew["Serums"])]
           , ["Fragments", "Body " G.rew["Body fragments"] "  Defense " G.rew["Defense fragments"] "  Support " G.rew["Support fragments"] "  Offense " G.rew["Offense fragments"]]]
    other := ""
    for grp in ["Masks", "Parchments", "Slimes"]
        if G.rew[grp]
            other .= (other = "" ? "" : "  ") grp " " G.rew[grp]
    if (G.rewOther)
        other .= (other = "" ? "" : "  ") "Unknown " G.rewOther
    if (other != "")
        rows.Push(["Other", other])
    out := ""
    for r in rows
        out .= Format("{:-10} {}`n", r[1], r[2])
    return RTrim(out, "`n")
}

; A game ran past the time limit: tell Discord (with a picture) before rejoining.
GameTooLong() {
    if (G.disc != "" || !RobloxRunning())
        return                  ; a disconnect/crash, not a slow game - that gets its own message
    lim := FmtMS(GameLimitMs() // 1000)
    Status("Game went past " lim " - rejoining")
    Notify("This game went past **" lim "** - looks stuck, joining back.", SaveShot("too-long"), "warn")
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
; auth = "Bot <token>" to post as the Discord bot instead of a webhook.
; async = don't wait: returns the request (BotReplies checks it later), or 0.
SendWebhook(url, msg, img := "", card := "", auth := "", async := false) {
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(5000, 5000, 10000, 20000)
        req.Open("POST", url, async)
        if (auth != "") {
            req.SetRequestHeader("Authorization", auth)
            req.SetRequestHeader("User-Agent", BOT_UA)
        }
        who := auth != "" ? "" : '"username":"' JsonEsc(APP_NAME) '",'
        json := card != "" ? '{' who '"embeds":[' card ']}'
                           : '{' who '"content":"' JsonEsc(msg) '"}'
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
            ; send the text as UTF-8 bytes (a plain string would lose letters like the degree sign)
            jb := Buffer(StrPut(json, "UTF-8")), jLen := StrPut(json, jb, "UTF-8") - 1
            arr := ComObjArray(0x11, jLen)
            pData := 0
            DllCall("oleaut32\SafeArrayAccessData", "Ptr", ComObjValue(arr), "Ptr*", &pData)
            DllCall("RtlMoveMemory", "Ptr", pData, "Ptr", jb, "UPtr", jLen)
            DllCall("oleaut32\SafeArrayUnaccessData", "Ptr", ComObjValue(arr))
            req.SetRequestHeader("Content-Type", "application/json; charset=utf-8")
            req.Send(arr)
        }
        return async ? req : req.Status
    }
    return 0
}

FmtMS(sec) => Format("{}:{:02}", sec // 60, Mod(sec, 60))

; ------------------------- DISCORD CONTROL ----------------------------------
; A Discord bot reads one channel every second and answers commands like !stop.
; Webhooks can only send, so this needs a bot (token + channel on the Discord control page).
; Reading is done in the background (async), so it never holds up the fight timing.
BotHelp() => "**Commands**`n``!start`` start farming`n``!pause`` pause`n``!resume`` go on after a pause`n"
    . "``!stop`` stop farming`n``!rejoin`` rejoin after this game`n``!status`` numbers + a picture`n"
    . "``!shot`` a picture of the screen`n``!switch raid`` / ``!switch mission`` farm the other one`n``!reset`` reset the stats`n``!help`` this list"

BotTick() {
    BotReplies()
    key := BOT_ON "|" BOT_TOKEN "|" BOT_CHANNEL
    if (key != BOT.key) {                 ; turned on / changed: start fresh, skip old messages
        BOT.key := key, BOT.req := "", BOT.last := "", BOT.primed := false
        BOT.noContent := false, BOT.state := "", BOT.next := 0
    }
    if (!BOT_ON || BOT_TOKEN = "" || BOT_CHANNEL = "")
        return BotShowState()
    if IsObject(BOT.req) {
        done := false
        try done := BOT.req.WaitForResponse(0)
        catch {
            BOT.req := "", BOT.state := "net", BOT.next := A_TickCount + 10000
            return BotShowState()
        }
        if !done {
            if (A_TickCount - BOT.sent > 20000) {
                try BOT.req.Abort()
                BOT.req := "", BOT.state := "net", BOT.next := A_TickCount + 5000
            }
            return BotShowState()
        }
        req := BOT.req, BOT.req := ""
        st := 0, body := ""
        try st := req.Status
        try body := BodyUtf8(req)
        BotGot(st, body)
        return BotShowState()
    }
    if (A_TickCount >= BOT.next) {
        try BotPoll()
        catch
            BOT.state := "net", BOT.next := A_TickCount + 10000
    }
    BotShowState()
}

; Ask Discord for the newest messages (doesn't wait for the answer).
BotPoll() {
    req := ComObject("WinHttp.WinHttpRequest.5.1")
    req.SetTimeouts(5000, 5000, 8000, 10000)
    ; the very first look only finds where the channel is now, so old commands don't run again
    q := BOT.primed ? "?limit=20&after=" (BOT.last = "" ? "0" : BOT.last) : "?limit=1"
    req.Open("GET", DISCORD_API "/channels/" BOT_CHANNEL "/messages" q, true)
    req.SetRequestHeader("Authorization", "Bot " BOT_TOKEN)
    req.SetRequestHeader("User-Agent", BOT_UA)
    req.Send()
    BOT.req := req, BOT.sent := A_TickCount
}

BotGot(st, body) {
    if (st = 429) {                       ; too fast: wait as long as Discord says
        wait := 5
        try wait := JsonLoad(body)["retry_after"] + 0
        BOT.next := A_TickCount + Ceil(wait * 1000) + 500
        return
    }
    if (st != 200) {
        BOT.state := st
        BOT.next := A_TickCount + (st = 401 || st = 403 || st = 404 ? 30000 : 10000)
        return
    }
    try msgs := JsonLoad(body)
    catch {
        BOT.state := "json", BOT.next := A_TickCount + 10000
        return
    }
    BOT.next := A_TickCount + 1000         ; next look in 1 s (well inside Discord's limits; 429 is handled above)
    ; oldest first
    list := []
    for m in msgs {
        i := list.Length + 1
        while (i > 1 && SnowGT(list[i - 1]["id"], m["id"]))
            i--
        list.InsertAt(i, m)
    }
    first := !BOT.primed
    BOT.primed := true
    for m in list {
        if SnowGT(m["id"], BOT.last)
            BOT.last := m["id"]
        if first
            continue
        au := m.Get("author", Map())
        if au.Get("bot", 0)
            continue                      ; its own answers (and other bots)
        txt := Trim(m.Get("content", ""))
        if (txt = "" && !m.Get("attachments", []).Length && !m.Get("embeds", []).Length && !m.Get("sticker_items", []).Length)
            BOT.noContent := true         ; Discord hides the text: Message Content Intent is off
        if (SubStr(txt, 1, 1) = "!") {
            BotTyping()                   ; "Duck is typing..." right away, while the answer is made
            BotCommand(txt, au.Get("username", "?"))
        }
    }
    BOT.state := BOT.noContent ? "intent" : "ok"
}

; Show "Duck is typing..." in the channel (in the background; Discord clears it when the answer lands).
BotTyping() {
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(5000, 5000, 5000, 5000)
        req.Open("POST", DISCORD_API "/channels/" BOT_CHANNEL "/typing", true)
        req.SetRequestHeader("Authorization", "Bot " BOT_TOKEN)
        req.SetRequestHeader("User-Agent", BOT_UA)
        req.Send("")
        BOT.typing := req                 ; keep it alive until it's sent
    }
}

; Discord ids are big numbers in text: longer = newer, same length = compare the text.
SnowGT(a, b) => StrLen(a) != StrLen(b) ? StrLen(a) > StrLen(b) : StrCompare(a, b) > 0

BotCommand(txt, who) {
    cmd := StrLower(RegExReplace(txt, "^!\s*(\S*).*$", "$1"))
    LogLine("Discord: !" cmd " from " who)
    Toast("Discord  ·  !" cmd, Lng("from {1}", who), "info", 2400)
    switch cmd {
        case "start":
            if G.running
                return BotSay("Already farming.")
            if !BuildOk(GAME_MODE) {
                SetTimer(StartMacro, -50)
                return BotSay("Can't start yet - on the PC, Duck shows the build first. Click **Yes, I followed it** there (tick **Don't show this again** so !start works next time).")
            }
            BotSay("Starting - " ModeName(GAME_MODE) ".", "", "start")
            SetTimer(StartMacro, -50)
        case "pause":
            if !G.running
                return BotSay("It isn't farming right now.")
            if G.paused
                return BotSay("Already paused. Type **!resume** to go on.")
            G.paused := true
            UpdateOverlay()
            BotSay("Paused. Type **!resume** to go on.")
        case "resume", "unpause", "continue":
            if !G.running
                return BotSay("It isn't farming right now - type **!start**.")
            if !G.paused
                return BotSay("It isn't paused.")
            G.paused := false
            UpdateOverlay()
            BotSay("Going on.")
        case "stop":
            if !G.running
                return BotSay("It isn't farming right now.")
            StopMacro()
            BotSay("Stopping.", "", "stop")
        case "reset":
            ResetStats()
            BotSay("Stats reset - games, wins, rewards, the rejoin countdown" (G.running ? " and run time" : "") " start over.")
        case "switch", "mode":
            arg := StrLower(Trim(RegExReplace(txt, "^!\s*\S*")))
            want := RegExMatch(arg, "^(raids?|female|ft|colossal|ct)\b") ? "raid" : RegExMatch(arg, "^(missions?|outskirts?)\b") ? "mission" : ""
            cur := G.running ? (G.HasOwnProp("switchTo") && G.switchTo != "" ? G.switchTo : G.mode) : GAME_MODE
            if (want = "")
                return BotSay("Type **!switch female**, **!switch colossal**, **!switch raid** (" StrTitle(RAID_NAME) ") or **!switch mission** (Outskirts). Now: " ModeName(cur) ".")
            pick := RegExMatch(arg, "^(female|ft)\b") ? "FEMALE TITAN" : RegExMatch(arg, "^(colossal|ct)\b") ? "COLOSSAL TITAN" : ""
            if (pick != "" && pick != RAID_NAME) {
                if G.running
                    return BotSay("To change the raid to " StrTitle(pick) ", type **!stop** first, then this again.")
                SetRaid(pick)
            }
            SetGameMode(want)
            if !G.running
                return BotSay("Switched to " ModeName(want) ". Type **!start** to farm.")
            if (G.mode = want) {
                G.switchTo := "", G.forceRejoin := false
                return BotSay("Already farming " ModeName(want) ".")
            }
            G.switchTo := want, G.forceRejoin := true
            UpdateOverlay()
            BotSay("OK - after this game it leaves and joins " ModeName(want) ".")
        case "rejoin":
            if !G.running
                return BotSay("It isn't farming right now - type **!start**.")
            G.forceRejoin := true
            UpdateOverlay()
            BotSay("OK - it rejoins after this game.")
        case "status":
            now := G.running ? (G.paused ? "**Paused**" : "**Farming**") : "**Not farming**"
            BotSay(now " - " (GAME_MODE = "raid" ? "Raids (" StrTitle(RAID_NAME) ")" : "Missions (Outskirts)")
                . (G.running ? "`nNow: " G.state : ""), ScreenJpg(), "update", G.startTick > 0)
        case "shot", "screen", "ss", "pic":
            img := ScreenJpg()
            BotSay(img != "" ? "Your screen right now." : "Couldn't take a picture.", img)
        case "help", "commands", "":
            BotSay(BotHelp())
        default:
            BotSay("No command called **!" cmd "**. Type **!help** for the list.")
    }
}

ModeName(mode) => mode = "raid" ? "Raids (" RaidTitle() ")" : "Missions (Outskirts, " MissionBuildName() ")"

; Missions or Raids for the next start (and the Home switch), saved right away.
; Pick another raid: the old one keeps what it had, the new one's own settings come in, and the
; window (if open) is drawn again - each raid has its own modifier list.
SetRaidBuild(b) {
    global RAID_BUILD
    if (b = RAID_BUILD)
        return
    SaveSettings()
    RAID_BUILD := b
    LoadRaidSet()
    SaveSettings()
    LogLine("raid build picked: " RaidTitle() " (" RAID_FILE ")")
    UI.rbuild := b
    if (SGWin() && DllCall("IsWindowVisible", "Ptr", SG.Hwnd))
        SetTimer(UIRebuild, -30)
}

SetRaid(name) {
    global RAID_NAME
    if (!RAIDS.Has(name) || name = RAID_NAME)
        return
    SaveSettings()
    RAID_NAME := name
    LoadRaidSet()
    SaveSettings()
    LogLine("raid picked: " RAID_NAME " (" RAID_DIFF ", " RAID_FILE ")")
    UI.raid := name
    if (SGWin() && DllCall("IsWindowVisible", "Ptr", SG.Hwnd))
        SetTimer(UIRebuild, -30)
}

SetGameMode(mode) {
    global GAME_MODE
    GAME_MODE := mode
    try IniWrite(mode, INI_FILE, "Settings", "Mode")
    UI.mode := mode
    if (SGWin() && DllCall("IsWindowVisible", "Ptr", SG.Hwnd))
        try UIRepaintChips()
}

; Answer in the bot's channel (in the background). If that fails, the webhook is used instead.
BotSay(msg, img := "", kind := "remote", stats := false) {
    card := DiscordCard(kind, msg, img != "", stats)
    req := SendWebhook(DISCORD_API "/channels/" BOT_CHANNEL "/messages", "", img, card, "Bot " BOT_TOKEN, true)
    if IsObject(req)
        BOT.pending.Push({req: req, t: A_TickCount, img: img, card: card})
    else if (WEBHOOK != "")
        SendWebhook(WEBHOOK, "", img, card)
}

; Answers still on their way: forget the finished ones, resend failed ones through the webhook.
BotReplies() {
    i := BOT.pending.Length
    while (i >= 1) {
        it := BOT.pending[i]
        done := true
        try done := it.req.WaitForResponse(0)
        if (done || A_TickCount - it.t > 30000) {
            st := 0
            try st := it.req.Status
            BOT.pending.RemoveAt(i)
            if (st < 200 || st >= 300) {
                LogLine("Discord bot: answer failed (" st ")")
                if (st = 403 || st = 401)
                    BOT.state := "send"
                if (WEBHOOK != "")
                    SendWebhook(WEBHOOK, "", it.img, it.card)
            }
        }
        i--
    }
}

; Check the token and channel, and say hello in the channel. Returns [ok, text].
BotCheck() {
    if (BOT_TOKEN = "" || BOT_CHANNEL = "")
        return [false, Lng("Paste the bot token and the channel ID first.")]
    me := BotApi("GET", "/users/@me")
    if (me.status != 200)
        return [false, BotWhy(me.status)]
    app := BotApi("GET", "/applications/@me")
    ch := BotApi("GET", "/channels/" BOT_CHANNEL)
    if (ch.status != 200)
        return [false, BotWhy(ch.status)]
    st := SendWebhook(DISCORD_API "/channels/" BOT_CHANNEL "/messages", "", "", DiscordCard("remote", "Connected. Type **!help** here to see the commands.", false, false), "Bot " BOT_TOKEN)
    if (st < 200 || st >= 300)
        return [false, BotWhy("send")]
    flags := 0
    try flags := Integer(app.json["flags"])
    if (app.status = 200 && !(flags & 0xC0000))      ; GATEWAY_MESSAGE_CONTENT (1<<18) or _LIMITED (1<<19)
        return [false, BotWhy("intent")]
    name := "?", chName := "?"
    try name := me.json["username"]
    try chName := ch.json["name"]
    return [true, Lng("Connected. {1} is listening in #{2}. Type !help there.", name, chName)]
}

; One request to Discord as the bot, waiting for the answer: {status, json}.
BotApi(method, path) {
    r := {status: 0, json: Map()}
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(5000, 5000, 8000, 8000)
        req.Open(method, DISCORD_API path, false)
        req.SetRequestHeader("Authorization", "Bot " BOT_TOKEN)
        req.SetRequestHeader("User-Agent", BOT_UA)
        req.Send()
        r.status := req.Status
        try r.json := JsonLoad(BodyUtf8(req))
    }
    return r
}

BotWhy(s) {
    switch s {
        case 401: return Lng("That bot token is wrong.")
        case 403: return Lng("The bot can't see that channel - add it to your server and let it view the channel.")
        case 404: return Lng("No channel with that ID.")
        case "intent": return Lng("It can't read your messages - turn on MESSAGE CONTENT INTENT on the Bot tab.")
        case "send": return Lng("It can read but can't write in that channel - give it Send Messages, Embed Links and Attach Files.")
        case "net", 0: return Lng("No internet?")
    }
    return Lng("Didn't work (error {1}).", s)
}

BotStateText() {
    if (BOT_TOKEN = "" || BOT_CHANNEL = "")
        return Lng("Not set up yet")
    if !BOT_ON
        return Lng("Off")
    return BOT.state = "ok" ? Lng("Listening") : BOT.state = "" ? Lng("Connecting...") : BotWhy(BOT.state)
}

; The live line on the Discord control page.
BotShowState() {
    if !(SG && SGC.Has("BotState"))
        return
    t := BotStateText()
    if (t = BOT.shown)
        return
    BOT.shown := t
    good := BOT_ON && BOT.state = "ok", bad := BOT_ON && BOT_TOKEN != "" && BOT_CHANNEL != "" && BOT.state != "ok" && BOT.state != ""
    SGC["BotState"].SetFont("c" (good ? C_GOOD : bad ? C_BAD : U_MUTE))
    SGC["BotState"].Value := t
}

BotTest(*) {
    UIApply()
    SetMsg("Checking...", true, C_AMBER)
    UIBusy(UI.botTestBtn, true)
    r := BotCheck()
    UIBusy(UI.botTestBtn, false)
    SetMsg(r[2], r[1])
}

; The answer of a request as text (Discord sends UTF-8).
BodyUtf8(req) {
    arr := req.ResponseBody
    n := arr.MaxIndex() + 1
    if (n <= 0)
        return ""
    p := 0
    DllCall("oleaut32\SafeArrayAccessData", "Ptr", ComObjValue(arr), "Ptr*", &p)
    s := StrGet(p, n, "UTF-8")
    DllCall("oleaut32\SafeArrayUnaccessData", "Ptr", ComObjValue(arr))
    return s
}

; A picture of the whole screen as debug\remote.jpg (its own grab, so it never disturbs
; the screen checks the farm is doing at that moment). Returns the path or "".
ScreenJpg() {
    path := A_ScriptDir "\debug\remote.jpg"
    try {
        DirCreate(A_ScriptDir "\debug")
        GpStart()
        w := A_ScreenWidth, h := A_ScreenHeight
        sdc := DllCall("GetDC", "Ptr", 0, "Ptr")
        mdc := DllCall("CreateCompatibleDC", "Ptr", sdc, "Ptr")
        hbm := DllCall("CreateCompatibleBitmap", "Ptr", sdc, "Int", w, "Int", h, "Ptr")
        obm := DllCall("SelectObject", "Ptr", mdc, "Ptr", hbm, "Ptr")
        DllCall("BitBlt", "Ptr", mdc, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", sdc, "Int", 0, "Int", 0, "UInt", 0x40CC0020)
        DllCall("SelectObject", "Ptr", mdc, "Ptr", obm)
        bmp := 0
        DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "Ptr", hbm, "Ptr", 0, "Ptr*", &bmp)
        clsid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "WStr", "{557CF401-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsid)   ; JPEG
        ok := DllCall("gdiplus\GdipSaveImageToFile", "Ptr", bmp, "WStr", path, "Ptr", clsid, "Ptr", 0) = 0
        DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
        DllCall("DeleteObject", "Ptr", hbm)
        DllCall("DeleteDC", "Ptr", mdc)
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", sdc)
        return ok ? path : ""
    }
    return ""
}

; ---- a small JSON reader (Discord's answers). Objects -> Map, arrays -> Array,
; numbers stay text (Discord ids are too big for numbers), true/false -> 1/0, null -> "".
JsonLoad(s) {
    p := 1
    return JVal(s, &p)
}

JVal(s, &p) {
    JWs(s, &p)
    ch := SubStr(s, p, 1)
    if (ch = "{") {
        obj := Map(), p++
        JWs(s, &p)
        if (SubStr(s, p, 1) = "}") {
            p++
            return obj
        }
        loop {
            JWs(s, &p)
            k := JStr(s, &p)
            JWs(s, &p)
            p++                                   ; the ":"
            obj[k] := JVal(s, &p)
            JWs(s, &p)
            c := SubStr(s, p, 1), p++
            if (c = "}")
                return obj
            if (c != ",")
                throw Error("bad JSON")
        }
    }
    if (ch = "[") {
        arr := [], p++
        JWs(s, &p)
        if (SubStr(s, p, 1) = "]") {
            p++
            return arr
        }
        loop {
            arr.Push(JVal(s, &p))
            JWs(s, &p)
            c := SubStr(s, p, 1), p++
            if (c = "]")
                return arr
            if (c != ",")
                throw Error("bad JSON")
        }
    }
    if (ch = '"')
        return JStr(s, &p)
    if !RegExMatch(s, "A)-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?|true|false|null", &m, p)
        throw Error("bad JSON")
    p += m.Len
    v := m[0]
    return v = "true" ? 1 : v = "false" ? 0 : v = "null" ? "" : v
}

JWs(s, &p) {
    while (p <= StrLen(s) && InStr(" `t`r`n", SubStr(s, p, 1)))
        p++
}

JStr(s, &p) {
    if !RegExMatch(s, 'A)"((?:[^"\\]++|\\.)*+)"', &m, p)
        throw Error("bad JSON")
    p += m.Len
    t := m[1]
    if !InStr(t, "\")
        return t
    out := "", i := 1
    while (j := InStr(t, "\", , i)) {
        out .= SubStr(t, i, j - i)
        c := SubStr(t, j + 1, 1)
        if (c = "u") {
            out .= Chr(Integer("0x" SubStr(t, j + 2, 4)))
            i := j + 6
        } else {
            out .= c = "n" ? "`n" : c = "t" ? "`t" : c = "r" ? "`r" : c = "b" ? "`b" : c = "f" ? "`f" : c
            i := j + 2
        }
    }
    return out SubStr(t, i)
}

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
    menus := []                           ; "lobby 0.10" ... shown 4 to a line so none get cut in half
    for name, v in sc.scores
        menus.Push(Format("{} {:.2f}", name, v))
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
    lines := [{mono: Format("HUD {:.2f}   Leave {:.2f}   Modifiers {:.2f}", s.hud, s.leave, s.mod)}
            , {mono: Format("Retry {:.2f}   Border {:.2f}   Title {:.2f}", s.retry, s.border, s.title)}]
    ; spread them evenly over rows of at most 4; later rows are indented under the first
    ; (non-breaking spaces, so the wrapping doesn't trim the indent)
    per := menus.Length ? Ceil(menus.Length / Ceil(menus.Length / 4)) : 4
    indent := "", row := ""
    loop 7
        indent .= Chr(0xA0)
    for i, item in menus {
        row .= (row = "" ? (i = 1 ? "Menus" Chr(0xA0) Chr(0xA0) : indent) : "  ") item
        if (Mod(i, per) = 0 || i = menus.Length)
            lines.Push({mono: row}), row := ""
    }
    if (extra != "")
        lines.Push(Trim(extra, "`n"))
    lines.Push(Lng("Screen {1}x{2}", A_ScreenWidth, A_ScreenHeight))
    Toast(Lng("It sees: {1}", StrUpper(sc.name) res), lines, "info", 9000)
}

; ---------------------------- OVERLAY ---------------------------------------
; The small box in the top-right corner while you play. It sits where none of the
; screen checks look, so it can stay visible in screenshots and recordings.
; The whole box is one GDI+ picture on a layered window (UpdateLayeredWindow): rounded corners
; that really are see-through, smooth text, and it grows taller when more kinds of rewards drop.
; Clicks go straight through it to the game, except on its buttons (see OVTabPaint). Icons come from
; Windows' own icon font (Segoe MDL2 Assets).
BuildOverlay(offscreen := false) {
    global OV, OVT
    OVS.offscreen := offscreen, OVS.key := "", OVS.tabKey := ""
    ; +E0x80000 layered (per-pixel see-through), +E0x20 clicks pass through
    OV := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x80000", APP_NAME " overlay")
    OV.Show("NoActivate x" (offscreen ? -3000 : A_ScreenWidth - 40) " y70 w10 h10")
    ; the buttons are a see-through window of their own on top of the box: only the buttons take
    ; clicks (a fully see-through pixel lets the click through), the rest of the box still lets clicks
    ; through to the game. Tucked away, that same window is the tab. +E0x08000000: clicking it never
    ; takes the focus away from Roblox.
    OVT := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x08000000 +Owner" OV.Hwnd, APP_NAME " overlay arrow")
    OVT.Show("NoActivate x" (offscreen ? -3000 : A_ScreenWidth - 40) " y70 w10 h10")
    OnMessage(0x201, OVTabClick)          ; WM_LBUTTONDOWN
    OnMessage(0x200, OVTabMove)           ; WM_MOUSEMOVE: hover + its tooltip
    OnMessage(0x20, OVTabCursor)          ; WM_SETCURSOR
    if (OV_VIEW != "full" && !offscreen)
        OV.Hide()
    if (OV_VIEW = "hidden" && !offscreen)
        OVT.Hide()
    UpdateOverlay()
}

; A button on the box clicked (or the tab on the screen edge: back to the box).
OVTabClick(wParam, lParam, msg, hwnd) {
    if (!OVT || hwnd != OVT.Hwnd)
        return
    if (OV_VIEW != "full") {
        OVSetView("full")
        return 0
    }
    OVAct(OVHitXY((lParam & 0xFFFF) / UI_S, ((lParam >> 16) & 0xFFFF) / UI_S))
    return 0
}

; Which button of the box is at (x, y) (box units) - "" = none.
OVHitXY(x, y) {
    for ht in OVS.hits
        if (x >= ht.x && x < ht.x + ht.w && y >= ht.y && y < ht.y + ht.h)
            return ht.act
    return ""
}

; What the box's buttons do: the same as their keys.
OVAct(act) {
    switch act {
        case "panel":
            TipHide("ov")
            ShowSettings()
        case "hide":
            TipHide("ov")
            OVSetView("small")
            return
        case "quit":                       ; first click asks (red for 3 s), the second one closes Duck
            if (OVS.quitArm && A_TickCount - OVS.quitArm < 3000)
                QuitDuck()
            OVS.quitArm := A_TickCount
            SetTimer(OVQuitDisarm, -3000)
            OVS.key := ""
            OVPaint()
            OVTip("quit")
            return
        case "start": StartMacro()
        case "pause": TogglePause()
        case "stop": StopMacro()
        case "check": PanelTest()
        default: return
    }
    OVS.key := ""
    UpdateOverlay()
}

OVQuitDisarm() {
    OVS.quitArm := 0
    OVS.key := ""
    OVPaint()
    if (OVS.hover = "quit")
        OVTip("quit")
}

; Mouse over the box's buttons: light up the one it's on, and show what it does + its key.
OVTabMove(wParam, lParam, msg, hwnd) {
    if (!OVT || hwnd != OVT.Hwnd || OV_VIEW != "full")
        return
    OVHoverWatch()
    SetTimer(OVHoverWatch, 100)
}

OVHoverWatch() {
    act := ""
    if (OVT && OV_VIEW = "full" && !OVS.pass && DllCall("IsWindowVisible", "Ptr", OVT.Hwnd)) {
        pt := Buffer(8, 0)
        DllCall("GetCursorPos", "Ptr", pt)
        WinGetPos(&wx, &wy, , , "ahk_id " OVT.Hwnd)
        act := OVHitXY((NumGet(pt, 0, "Int") - wx) / UI_S, (NumGet(pt, 4, "Int") - wy) / UI_S)
    }
    if (act != OVS.hover) {
        OVS.hover := act
        OVS.tabKey := ""
        OVTabPaint()
        OVTip(act)
    }
    if (act = "")
        SetTimer(OVHoverWatch, 0)
}

OVTip(act) {
    txt := act = "panel" ? Lng("Settings") : act = "hide" ? Lng("Hide")
        : act = "quit" ? (OVS.quitArm ? Lng("Click again to close Duck") : Lng("Close Duck"))
        : act = "check" ? Lng("Previews what the bot detects on screen right now.") : ""
    ht := ""
    for h in OVS.hits
        if (h.act = act)
            ht := h
    if (txt = "" || !ht) {
        TipHide("ov")
        return
    }
    WinGetPos(&wx, &wy, , , "ahk_id " OVT.Hwnd)
    TipShow(txt, act = "check" ? "" : KeyShort(KEYS[act]), wx + ht.x * UI_S, wy + ht.y * UI_S, ht.w * UI_S, ht.h * UI_S, "ov")
}

; A hand cursor over the arrow.
OVTabCursor(wParam, lParam, msg, hwnd) {
    if (OVT && wParam = OVT.Hwnd) {
        DllCall("SetCursor", "Ptr", DllCall("LoadCursor", "Ptr", 0, "Ptr", 32649, "Ptr"))
        return 1
    }
}

; Hide key: box -> tucked to the side -> hidden -> box ...
OVCycle(*) => OVSetView(OV_VIEW = "full" ? "small" : OV_VIEW = "small" ? "hidden" : "full")

OVSetView(v) {
    global OV_VIEW
    OV_VIEW := v
    OVS.hover := ""
    TipHide("ov")
    try IniWrite(v, INI_FILE, "Settings", "BoxView")
    OVS.key := "", OVS.tabKey := ""
    if !OV
        return
    if (v = "hidden") {
        OV.Hide(), OVT.Hide()
        Toast(Lng("Box hidden"), [{key: K("hide"), text: Lng("brings it back")}])
        return
    }
    if (v = "full")
        DllCall("ShowWindow", "Ptr", OV.Hwnd, "Int", 8)   ; SW_SHOWNA: show without taking focus
    else
        OV.Hide()
    OVPaint()
    DllCall("ShowWindow", "Ptr", OVT.Hwnd, "Int", 8)
    OVKeepOnTop()
}

; Short key name for the little box: "^F8" -> "C-F8"
KeyShort(hk) {
    base := RegExReplace(hk, "^[\^!+#]+")
    mods := SubStr(hk, 1, StrLen(hk) - StrLen(base))
    pre := (InStr(mods, "^") ? "C" : "") (InStr(mods, "!") ? "A" : "") (InStr(mods, "+") ? "S" : "") (InStr(mods, "#") ? "W" : "")
    base := StrLen(base) = 1 ? StrUpper(base) : RegExReplace(base, "^Numpad", "Num")
    return (pre != "" ? pre "-" : "") base
}

Status(text) {
    if (text != G.state) {
        LogLine(text)
        if RegExMatch(text, "^Stopped - press")
            HomeLog(Lng("Stopped"), "info")
        else if RegExMatch(text, "^(Rejoining|Game went past|Disconnected|Stuck|Stopped by itself|Roblox isn't open)")
            HomeLog(TS(text), InStr(text, "Stuck") = 1 ? "bad" : "warn")
    }
    G.state := text
    UpdateOverlay()
}

UpdateOverlay(*) {
    if !OV
        return
    OVKeepOnTop()
    OVPaint()
    UpdatePanel()
}

; When Roblox is focused or restarted in fullscreen it can end up above the box, even though the
; box is "always on top" (running the macro as Administrator happened to stop that). So every
; second, if the box isn't the top window, move it back to the top without taking focus.
; Skipped while the F10 panel is in front, so the box doesn't cover the panel.
OVKeepOnTop() {
    if (OVS.offscreen || !OV || !OVT)
        return
    if (SGWin() && WinActive("ahk_id " SG.Hwnd))
        return
    wins := OV_VIEW = "full" ? [OV, OVT] : OV_VIEW = "small" ? [OVT] : []
    if !wins.Length
        return
    ; already on top of everything (the box may only have its arrow above it)? then leave it alone
    ok := true
    for w in wins {
        if !DllCall("IsWindowVisible", "Ptr", w.Hwnd)
            return
        prev := DllCall("GetWindow", "Ptr", w.Hwnd, "UInt", 3, "Ptr")     ; GW_HWNDPREV: the window above it
        if !((prev = 0 || (w != OVT && prev = OVT.Hwnd)) && (WinGetExStyle(w) & 0x8))   ; WS_EX_TOPMOST
            ok := false
    }
    if ok
        return
    ; HWND_TOPMOST, SWP_NOSIZE|SWP_NOMOVE|SWP_NOACTIVATE|SWP_NOOWNERZORDER (box first, arrow above it)
    for w in wins
        DllCall("SetWindowPos", "Ptr", w.Hwnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x213)
}

OVPaint(savePath := "") {
    if (OV_VIEW != "full" && savePath = "") {
        if (OV_VIEW = "small")
            OVTabPaint()          ; tucked to the side: only the tab
        return
    }
    st := OVState(&stCol)
    stName := Lng(st = "play" ? "Running" : st = "pause" ? "Paused" : "Ready")
    runT := G.startTick && G.running ? FmtTime(A_TickCount - G.startTick) : ""
    msg := (G.paused ? Lng("Paused -") " " : "") TS(G.state) (G.forceRejoin && G.running ? "  " Lng("(rejoin next)") : "")
    modeTxt := IsRaid() ? Lng("Raids") "  ·  " RaidTitle() "  ·  " StrTitle(RAID_DIFF) : MissionWhere()
    if (G.server != "")                    ; which lobby it joined through: your VIP server or a normal one
        modeTxt .= "  ·  " (G.server = "vip" ? "VIP" : Lng("Normal"))
    lim := Max(GameLimitMs() // 1000, 1)
    gs := G.hudAt ? (A_TickCount - G.hudAt) // 1000 : -1
    nextRj := REJOIN_EVERY > 0 ? Max(REJOIN_EVERY - G.sinceRejoin, 0) : "-"
    items := RewardItems()
    scr := ScreenText(&scrOk)
    ; up top: small icon buttons (their key shows on hover); at the bottom: the 4 live controls,
    ; the main one (Start when idle, Pause / Resume while farming) in orange
    tops := [["panel", ICO.gear], ["hide", ICO.hide], ["quit", ICO.quit]]
    btns := [["start", "Start"], ["pause", G.paused ? "Resume" : "Pause"], ["stop", "Stop"], ["check", "Vision"]]
    armed := OVS.quitArm && A_TickCount - OVS.quitArm < 3000
    recTxt := RecText(), recCustom := RecInfo().custom
    sig := OV_VIEW "|" st "|" runT "|" msg "|" modeTxt "|" recTxt "|" gs "|" lim "|" nextRj "|" G.missions "|" G.wins "|" G.fails "|" scr scrOk "|" armed
    for b in btns
        sig .= "|" KEYS[b[1]]
    for it in items
        sig .= "|" it[1] it[2]
    if (sig = OVS.key && savePath = "")
        return
    OVS.key := sig

    ; the box never grows past what it was (the screen checks read around it)
    W := OV_W, pad := 18, inner := W - pad - 16
    lines := GpWrap(OVMeasure(), msg, 14.5, F_UI, inner, 2)
    gold := "", rest := []
    for it in items {
        if (gold = "" && it[1] = "Gold")
            gold := it
        else
            rest.Push(it)
    }
    rows := Ceil(rest.Length / 2)
    H := 250 + lines.Length * 20 + (gold ? 19 : 0) + rows * 19 + (scrOk ? 0 : 26)
    c := OVCanvas(Round(W * UI_S), Round(H * UI_S))
    boxX := OVS.offscreen ? -3000 : A_ScreenWidth - c.w - 12

    ; card: 94% warm obsidian, a hairline edge and a faint lit rim along the top
    GpRound(c, 0.5, 0.5, W - 1, H - 1, 10, C_BOX, U_LINE2)
    GpRound(c, 10, 1.5, W - 20, 1 / UI_S, 0, "60" U_RIM)

    ; header: the duck + name, the state and how long it's been running, the 3 icon buttons
    y := 14
    GpLogo(c, pad - 2, y, 24)
    GpText(c, APP_NAME, pad + 28, y, 60, 24, 14, U_TEXT, F_UI, 0)
    ix := W - 16 - 3 * 22 - 2 * 4
    OVS.boxX := boxX, OVS.ax := ix
    OVS.hits := []
    for i, tb in tops {
        bx := ix + (i - 1) * 26
        hot := tb[1] = "quit" && armed
        if hot
            GpRound(c, bx, y + 1, 22, 22, 5, C_BADBG, C_BAD)
        else
            GpRaised(c, bx, y + 1, 22, 22, 5, U_SURF2, U_LINE2, U_HI)
        GpText(c, tb[2], bx, y + 1, 22, 22, 9, hot ? C_BAD : U_BODY, "Segoe MDL2 Assets", 1)
        OVS.hits.Push({x: bx, y: y + 1, w: 22, h: 22, act: tb[1]})
    }
    ; the state as a compact pill (dot + word + run time), right next to the icon buttons
    sx := pad + 30 + GpTextW(c, APP_NAME, 14, F_UI) + 8, room := ix - 6 - sx
    sTxt := stName (runT != "" ? "  " runT : ""), spx := 11.5
    while (spx > 9 && GpTextW(c, sTxt, spx, F_UI) + 28 > room)
        spx -= 0.5
    pw := Min(GpTextW(c, sTxt, spx, F_UI) + 28, room)
    GpStatusPill(c, ix - 6 - pw, y + 1, 22, sTxt, stCol, spx, pw)
    y += 24 + 8

    ; what it's farming: Missions or Raids (and which)
    GpText(c, modeTxt, pad, y, inner, 16, 11, U_MUTE, "Segoe UI", 0)
    y += 18
    ; which recording: the original (green dot) or someone's own (orange dot)
    GpRound(c, pad + 1, y + 5, 7, 7, 3.5, recCustom ? U_TINTT : C_GOOD)
    GpText(c, recTxt, pad + 14, y, inner - 14, 16, 11, U_MUTE, "Segoe UI", 0)
    y += 16 + 8

    ; what it's doing right now (up to two lines)
    for tl in lines {
        GpText(c, tl, pad, y, inner, 20, 14.5, U_TEXT, F_UI, 0)
        y += 20
    }
    y += 10

    ; this game against the time limit: the clock right-aligned (Gold below lines up with it),
    ; yellow near the end
    late := gs >= 0 && gs / lim >= 0.8
    GpText(c, Lng("This game") "  ·  " Lng("max {1}", FmtMS(lim)), pad, y, inner - 64, 22, 11, U_MUTE, "Segoe UI", 0)
    GpText(c, gs >= 0 ? FmtMS(gs) : "-:--", pad, y, inner, 22, 16, late ? C_AMBER : U_TEXT, F_NUM, 2)
    y += 22 + 8

    ; games, wins, losses, games until the next rejoin: bright numbers, readable words
    x := pad
    segs := [[G.missions, Lng("games")], [G.wins, Lng("won")], [G.fails, Lng("lost")], [nextRj, Lng("to rejoin")]]
    ; longer languages: shrink the row until it fits the box
    fs := 1.0
    loop 4 {
        tot := 0
        for seg in segs
            tot += GpTextW(c, String(seg[1]), 14 * fs, F_NUM) + 3 + GpTextW(c, seg[2], 11.5 * fs, "Segoe UI") + 13 * fs
        if (tot - 13 * fs <= inner)
            break
        fs -= 0.08
    }
    for seg in segs {
        v := String(seg[1])
        vw := GpTextW(c, v, 14 * fs, F_NUM)
        GpText(c, v, x, y, vw + 4, 18, 14 * fs, seg[2] = Lng("lost") && G.fails > 0 ? C_BAD : U_TEXT, F_NUM, 0)
        x += vw + 3
        lw := GpTextW(c, seg[2], 11.5 * fs, "Segoe UI")
        GpText(c, seg[2], x, y + 1, lw + 4, 18, 11.5 * fs, U_BODY, "Segoe UI", 0)
        x += lw + 13 * fs
    }
    y += 18 + 12
    GpRound(c, pad, y, inner, 1, 0, U_LINE)
    y += 12

    ; rewards since Start: Gold on its own line (right-aligned, under the clock), then two columns
    GpText(c, Lng("Rewards since Start"), pad, y, inner, 16, 11, U_BODY, "Segoe UI Semibold", 0)
    y += 18
    if gold {
        GpDot(c, pad + 3.5, y + 9.5, 3.5, gold[3])
        GpText(c, gold[1], pad + 13, y, inner - 110, 19, 11.5, U_BODY, "Segoe UI", 0)
        GpText(c, gold[2], pad, y, inner, 19, 13, U_TEXT, F_NUM, 2)
        y += 19
    }
    GpRewardGrid(c, rest, pad, y, inner, 2, 19, 11.5, 16)
    y += rows * 19 + 6

    ; screen problem (not fullscreen, not 16:9) - only shown when there is one
    if !scrOk {
        GpRound(c, pad, y - 2, inner, 22, 5, "24" C_AMBER)
        GpText(c, Chr(0xE7BA), pad + 8, y - 2, 16, 22, 10.5, C_AMBER, "Segoe MDL2 Assets", 0)
        GpText(c, scr, pad + 28, y - 2, inner - 34, 22, 11, C_AMBER, "Segoe UI Semibold", 0)
        y += 26
    }
    GpRound(c, pad, y, inner, 1, 0, U_LINE)
    y += 12

    ; the 4 live controls: name + its key as a keycap
    main := !G.running ? "start" : "pause"
    bw := (inner - 3 * 6) / 4
    fpx := 12                              ; one size for all four: the biggest that fits the longest
    for b in btns
        while (fpx > 8.5 && GpTextW(c, Lng(b[2]), fpx, F_UI) + 5 + GpTextW(c, KeyShort(KEYS[b[1]]), fpx - 2, F_NUM) + 10 > bw - 8)
            fpx -= 0.5
    for i, b in btns {
        bx := pad + (i - 1) * (bw + 6)
        isMain := b[1] = main
        dim := (b[1] = "start" && G.running) || ((b[1] = "pause" || b[1] = "stop") && !G.running)
        if isMain
            GpRaised(c, bx, y, bw, 30, 6, U_ACC, U_ACCD, U_ACCHI)
        else if dim                         ; can't be pressed right now: flat, no lit edge
            GpRound(c, bx, y, bw, 30, 6, U_SURF, U_LINE)
        else
            GpRaised(c, bx, y, bw, 30, 6, U_SURF2, U_LINE2, U_HI)
        lab := Lng(b[2]), kt := KeyShort(KEYS[b[1]])
        lw := GpTextW(c, lab, fpx, F_UI), kw := GpTextW(c, kt, fpx - 2, F_NUM) + 10
        x0 := bx + (bw - (lw + 5 + kw)) / 2
        txc := isMain ? U_INKD : dim ? U_DIS : U_TEXT
        GpText(c, lab, x0, y, lw + 4, 30, fpx, txc, F_UI, 0)
        GpRound(c, x0 + lw + 5, y + 7, kw, 16, 4, isMain ? "30" U_INKD : U_FIELD, isMain ? "" : U_LINE2)
        GpText(c, kt, x0 + lw + 5, y + 7, kw, 16, fpx - 2, isMain ? U_INKD : dim ? U_DIS : U_BODY, F_NUM, 1)
        OVS.hits.Push({x: bx, y: y, w: bw, h: 30, act: b[1]})
    }
    OVS.boxH := H
    OVPush(c, savePath, boxX)
    OVTabPaint()
}

; Farming / paused / stopped, and its flare colour.
OVState(&col) {
    st := G.running ? (G.paused ? "pause" : "play") : "stop"
    col := st = "play" ? C_GOOD : st = "pause" ? C_AMBER : C_IDLE
    return st
}

; The arrow button on the box (22 x 22): points right = tuck the box away to the side.
OVArrow(c, x, y) {
    GpRound(c, x, y, 22, 22, 5, U_SURF2, U_LINE2)
    GpText(c, ICO.right, x, y, 22, 22, 8.5, U_BODY, "Segoe MDL2 Assets", 1)
}

; The click-catching window. Over the box: as big as the box and see-through, except the buttons
; (almost invisible, so they take clicks; the one under the mouse lit up). Tucked away: a slim tab on
; the right edge of the screen with an arrow pointing back out and a short flare in the farm's colour.
; Only redrawn when something on it changed.
OVTabPaint(savePath := "") {
    if !OVT
        return
    st := OVState(&stCol)
    if (OV_VIEW = "small") {
        w := 30, h := 64
        x := OVS.offscreen ? -3000 : A_ScreenWidth - Round(w * UI_S)
        y := 70
    } else {
        w := OV_W, h := OVS.boxH
        x := OVS.boxX, y := 70
    }
    key := OV_VIEW "|" st "|" x "|" y "|" h "|" OVS.hover
    if (key = OVS.tabKey && savePath = "")
        return
    OVS.tabKey := key
    c := OVCanvas(Round(w * UI_S), Round(h * UI_S))
    if (OV_VIEW = "small") {
        ; rounded on the left only: the right side runs off the edge of the screen
        GpRound(c, 0.5, 0.5, w + 16, h - 1, 10, C_BOX, U_LINE2)
        GpText(c, ICO.left, 0, 8, w, 24, 10, U_TEXT, "Segoe MDL2 Assets", 1)
        GpDot(c, w / 2, h - 18, 3.5, StatusTone(stCol, &_))
    } else
        for ht in OVS.hits
            GpRound(c, ht.x, ht.y, ht.w, ht.h, 6, ht.act = OVS.hover ? "2AFFFFFF" : "01000000")
    OVPush(c, savePath, x, y, OVT)
}

; A see-through canvas for the layered window: a 32-bit DIB that GDI+ draws into directly
; (premultiplied alpha, which is what UpdateLayeredWindow wants).
OVCanvas(wPx, hPx) {
    GpStart()
    bi := Buffer(40, 0)
    NumPut("UInt", 40, bi, 0), NumPut("Int", wPx, bi, 4), NumPut("Int", -hPx, bi, 8)
    NumPut("UShort", 1, bi, 12), NumPut("UShort", 32, bi, 14)
    hdc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    bits := 0
    hbm := DllCall("CreateDIBSection", "Ptr", hdc, "Ptr", bi, "UInt", 0, "Ptr*", &bits, "Ptr", 0, "UInt", 0, "Ptr")
    obm := DllCall("SelectObject", "Ptr", hdc, "Ptr", hbm, "Ptr")
    bmp := 0, gr := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", wPx, "Int", hPx, "Int", wPx * 4, "Int", 0xE200B, "Ptr", bits, "Ptr*", &bmp)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &gr)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", gr, "Int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", gr, "Int", 4)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", gr, "Int", 4)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", gr, "UInt", 0)
    DllCall("gdiplus\GdipScaleWorldTransform", "Ptr", gr, "Float", UI_S, "Float", UI_S, "Int", 0)
    return {bmp: bmp, gr: gr, hdc: hdc, hbm: hbm, obm: obm, w: wPx, h: hPx}
}

; Put the finished picture on screen, top-right (12 px from the edge, 70 px down).
OVPush(c, savePath := "", x := "", y := 70, win := "", alpha := 255) {
    DllCall("gdiplus\GdipFlush", "Ptr", c.gr, "Int", 1)
    if (savePath != "") {
        clsid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsid)
        DllCall("gdiplus\GdipSaveImageToFile", "Ptr", c.bmp, "WStr", savePath, "Ptr", clsid, "Ptr", 0)
    }
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", c.gr)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", c.bmp)
    pt := Buffer(8), sz := Buffer(8), src := Buffer(8, 0), blend := Buffer(4)
    NumPut("Int", x != "" ? x : OVS.offscreen ? -3000 : A_ScreenWidth - c.w - 12, "Int", y, pt)
    NumPut("Int", c.w, "Int", c.h, sz)
    NumPut("UChar", 0, "UChar", 0, "UChar", alpha, "UChar", 1, blend)    ; AC_SRC_OVER, alpha, AC_SRC_ALPHA
    DllCall("UpdateLayeredWindow", "Ptr", (win ? win : OV).Hwnd, "Ptr", 0, "Ptr", pt, "Ptr", sz, "Ptr", c.hdc, "Ptr", src
        , "UInt", 0, "Ptr", blend, "UInt", 2)
    DllCall("SelectObject", "Ptr", c.hdc, "Ptr", c.obm)
    DllCall("DeleteObject", "Ptr", c.hbm)
    DllCall("DeleteDC", "Ptr", c.hdc)
}

; ---- toasts: short messages at the top of the screen --------------------------
; A dark card like the box: a coloured icon, a title, and lines under it (plain text, a keycap
; + text, or monospace numbers). It slides down a little while fading in, then fades out.
; Clicks go through it, it never takes focus, and the macro's own screen checks can't see it.

; kind: "info", "good", "warn" or "bad". lines: a string or an array of:
;   "text"  |  {key: "F5", text: "brings it back"}  |  {mono: "HUD 0.12  Leave 0.91"}
; The icon disc says the kind: green good, yellow warn, red bad, grey info.
Toast(title, lines := "", kind := "info", ms := 2600, savePath := "") {
    static icons := Map("info", Chr(0xE946), "good", Chr(0xE73E), "warn", Chr(0xE7BA), "bad", Chr(0xEA39))
    col := kind = "good" ? C_GOOD : kind = "warn" ? C_AMBER : kind = "bad" ? C_BAD : U_BODY
    if (savePath = "" && (kind = "bad" || kind = "warn"))       ; problems also go into Home's Live Log
        HomeLog(title (!IsObject(lines) && lines != "" ? ":  " lines : ""), kind)
    if !IsObject(lines)
        lines := lines = "" ? [] : [lines]
    if (savePath = "" && TOASTW.HasOwnProp("save"))     ; --seestest: save instead of showing
        savePath := TOASTW.save
    mc := OVMeasure()
    L := 60
    need := GpTextW(mc, title, 13.5, F_UI)
    for tl in lines
        need := Max(need, ToastLineW(mc, tl))
    W := Round(Min(600, Max(280, L + need + 24)))
    tw := W - L - 20
    ; long text wraps (up to 3 lines each)
    rows := []
    for tl in lines {
        if (IsObject(tl) && tl.HasOwnProp("key")) {
            rows.Push(tl)
            continue
        }
        mono := IsObject(tl)
        for part in GpWrap(mc, StrReplace(mono ? tl.mono : tl, "`n", " "), mono ? 10 : 10.5, mono ? F_NUM : "Segoe UI", tw, 3)
            rows.Push({text: part, mono: mono})
    }
    H := rows.Length ? 42 + rows.Length * 20 + 12 : 58
    c := OVCanvas(Round(W * UI_S), Round(H * UI_S))
    GpRound(c, 0.5, 0.5, W - 1, H - 1, 10, C_BOX, U_LINE2)
    GpRound(c, 10, 1.5, W - 20, 1 / UI_S, 0, "60" U_RIM)
    iy := rows.Length ? 14 : (H - 30) / 2
    tone := StatusTone(col, &tfill)
    GpRound(c, 16, iy - 1, 32, 32, 16, kind = "info" ? U_SURF2 : tfill)
    GpText(c, icons.Has(kind) ? icons[kind] : icons["info"], 16, iy - 1, 32, 32, 13, col, "Segoe MDL2 Assets", 1)
    GpText(c, title, L, rows.Length ? 13 : (H - 24) / 2, tw, 24, 13.5, U_TEXT, F_UI, 0)
    y := 41
    for r in rows {
        if r.HasOwnProp("key") {
            kw := GpTextW(c, r.key, 10, F_NUM) + 16
            GpRound(c, L, y + 2, kw, 18, 4, "0A0909")
            GpRaised(c, L, y, kw, 18, 4, U_SURF2, U_LINE2, U_HI)
            GpText(c, r.key, L, y, kw, 18, 10, U_TEXT, F_NUM, 1)
            GpText(c, r.text, L + kw + 8, y, tw - kw - 8, 19, 10.5, U_BODY, "Segoe UI", 0)
        } else
            GpText(c, r.text, L, y, tw, 20, r.mono ? 10 : 10.5, r.mono ? U_BODY : U_MUTE, r.mono ? F_NUM : "Segoe UI", 0)
        y += 20
    }
    g := ToastGui()
    if (savePath != "") {                 ; tests: just the picture
        OVPush(c, savePath, -4000, -4000, g, 0)
        return
    }
    TOASTW.x := (A_ScreenWidth - c.w) // 2, TOASTW.y := Round(44 * UI_S)
    OVPush(c, "", TOASTW.x, TOASTW.y - 8, g, 0)
    DllCall("ShowWindow", "Ptr", g.Hwnd, "Int", 8)                     ; SW_SHOWNA
    DllCall("SetWindowPos", "Ptr", g.Hwnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x213)
    TOASTW.t0 := A_TickCount, TOASTW.until := A_TickCount + ms
    SetTimer(ToastTick, 15)
}

ToastLineW(mc, tl) {
    if !IsObject(tl)
        return GpTextW(mc, tl, 10.5, "Segoe UI")
    if tl.HasOwnProp("key")
        return GpTextW(mc, tl.key, 10, F_NUM) + 24 + GpTextW(mc, tl.text, 10.5, "Segoe UI")
    return GpTextW(mc, tl.mono, 10, F_NUM)
}

ToastGui() {
    if !TOASTW.gui {
        TOASTW.gui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x80000 +E0x08000000", APP_NAME " message")
        TOASTW.gui.Show("NoActivate x-4000 y-4000 w10 h10")
        DllCall("SetWindowDisplayAffinity", "Ptr", TOASTW.gui.Hwnd, "UInt", 0x11)   ; screen checks never see it
    }
    return TOASTW.gui
}

; Fade + slide in, wait, fade out, hide.
ToastTick() {
    g := ToastGui(), t := A_TickCount
    if (t >= TOASTW.until + 240) {
        SetTimer(ToastTick, 0)
        g.Hide()
        return
    }
    p := Min(1, (t - TOASTW.t0) / 200)
    p := 1 - (1 - p) ** 3                              ; ease out
    a := t > TOASTW.until ? 1 - (t - TOASTW.until) / 240 : p
    pt := Buffer(8), blend := Buffer(4)
    NumPut("Int", TOASTW.x, "Int", Round(TOASTW.y - 8 * (1 - p)), pt)
    NumPut("UChar", 0, "UChar", 0, "UChar", Round(255 * Max(0, Min(1, a))), "UChar", 1, blend)
    DllCall("UpdateLayeredWindow", "Ptr", g.Hwnd, "Ptr", 0, "Ptr", pt, "Ptr", 0, "Ptr", 0, "Ptr", 0
        , "UInt", 0, "Ptr", blend, "UInt", 2)
}

; A tiny canvas kept around just for measuring text.
OVMeasure() {
    static mc := ""
    if !IsObject(mc)
        mc := GpCanvas(8, 8, "000000")
    return mc
}

; Split text into lines that fit width w (whole words). The last allowed line gets the rest
; and is cut with "..." when drawn.
GpWrap(c, txt, px, face, w, maxLines := 2) {
    out := [], cur := ""
    words := StrSplit(txt, " ")
    for i, wd in words {
        tryLine := cur = "" ? wd : cur " " wd
        if (cur = "" || GpTextW(c, tryLine, px, face) <= w) {
            cur := tryLine
            continue
        }
        out.Push(cur)
        cur := wd
        if (out.Length = maxLines - 1) {
            loop words.Length - i
                cur .= " " words[i + A_Index]
            break
        }
    }
    if (cur != "" || !out.Length)
        out.Push(cur)
    return out
}

; Rewards as a grid: coloured dot, name, amount on the right of each cell.
GpRewardGrid(c, items, x, y, w, cols, rowH, px, gap := 14) {
    cw := (w - gap * (cols - 1)) / cols
    for i, it in items {
        cx := x + Mod(i - 1, cols) * (cw + gap)
        cy := y + ((i - 1) // cols) * rowH
        vw := GpTextW(c, it[2], px, F_NUM)
        GpDot(c, cx + 3.5, cy + rowH / 2, 3.5, it[3])
        GpText(c, it[1], cx + 13, cy, Max(cw - 13 - vw - 4, 10), rowH, px, U_BODY, "Segoe UI", 0)
        GpText(c, it[2], cx, cy, cw, rowH, px, U_TEXT, F_NUM, 2)
    }
}

Cleanup(reason := "", *) {
    if (IsSet(DUCK_OPENED) && DUCK_OPENED)
        LogLine("Closed (" reason ")" (G.running ? " while farming" : ""))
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
    local f, m, act, k
    if !FileExist(INI_FILE)
        return
    REJOIN_EVERY       := Num(IniRead(INI_FILE, "Settings", "RejoinEvery", REJOIN_EVERY), REJOIN_EVERY)
    REJOIN_LAST        := REJOIN_EVERY > 0 ? REJOIN_EVERY : Max(1, Num(IniRead(INI_FILE, "Settings", "RejoinLast", REJOIN_LAST), REJOIN_LAST))
    MAX_REJOIN_TRIES   := Num(IniRead(INI_FILE, "Settings", "MaxRejoinTries", MAX_REJOIN_TRIES), MAX_REJOIN_TRIES)
    STOP_ON_FAILS      := false             ; (the switch was removed 2026-12-03: it always keeps trying)
    WEBHOOK            := Trim(IniRead(INI_FILE, "Settings", "Webhook", WEBHOOK))
    WEBHOOK_EVERY      := Num(IniRead(INI_FILE, "Settings", "WebhookEvery", WEBHOOK_EVERY), WEBHOOK_EVERY)
    COMBAT_ANCHOR_MS   := Num(IniRead(INI_FILE, "Settings", "FightStartOffsetMs", COMBAT_ANCHOR_MS), COMBAT_ANCHOR_MS)
    OVERTIME_KEYS      := Trim(IniRead(INI_FILE, "Settings", "OvertimeKeys", OVERTIME_KEYS))
    LANG           := Trim(IniRead(INI_FILE, "Settings", "Language", LANG))
    VIP_CODE           := VipClean(IniRead(INI_FILE, "Settings", "VipCode", VIP_CODE))
    TOUR_DONE          := Num(IniRead(INI_FILE, "Settings", "TourDone", 0), 0) >= TOUR_VERSION
    LOAD_TIMEOUT_MS    := Num(IniRead(INI_FILE, "Settings", "LoadTimeoutSec", LOAD_TIMEOUT_MS // 1000), LOAD_TIMEOUT_MS // 1000) * 1000
    MISSION_TIMEOUT_MS := Num(IniRead(INI_FILE, "Settings", "MissionTimeoutSec", MISSION_TIMEOUT_MS // 1000), MISSION_TIMEOUT_MS // 1000) * 1000
    REJOIN_TIMEOUT_MS  := Num(IniRead(INI_FILE, "Settings", "RejoinTimeoutSec", REJOIN_TIMEOUT_MS // 1000), REJOIN_TIMEOUT_MS // 1000) * 1000
    MOD_TARGETS        := Trim(IniRead(INI_FILE, "Settings", "Modifiers", MOD_TARGETS))
    RAID_NAME          := StrUpper(Trim(IniRead(INI_FILE, "Settings", "RaidName", RAID_NAME)))
    if !RAIDS.Has(RAID_NAME)
        RAID_NAME      := "FEMALE TITAN"
    RAID_BUILD         := IniRead(INI_FILE, "Settings", "RaidBuild", "oddball") = "nooddball" ? "nooddball" : "oddball"
    OV_VIEW           := IniRead(INI_FILE, "Settings", "BoxView", OV_VIEW)
    RUN_ADMIN          := Num(IniRead(INI_FILE, "Settings", "RunAsAdmin", RUN_ADMIN), 0) != 0
    BOT_TOKEN          := Trim(IniRead(INI_FILE, "Settings", "BotToken", BOT_TOKEN))
    BOT_CHANNEL        := RegExReplace(IniRead(INI_FILE, "Settings", "BotChannel", BOT_CHANNEL), "\D")
    BOT_ON             := Num(IniRead(INI_FILE, "Settings", "BotOn", BOT_ON), 0) != 0
    if !RegExMatch(OV_VIEW, "^(full|small|hidden)$")
        OV_VIEW        := "full"
    STUCK_MS          := Num(IniRead(INI_FILE, "Settings", "StuckSec", STUCK_MS // 1000), STUCK_MS // 1000) * 1000
    WEBHOOK_PICTURE    := Num(IniRead(INI_FILE, "Settings", "WebhookPicture", WEBHOOK_PICTURE), 1) != 0
    DISCORD_HIDE       := Trim(IniRead(INI_FILE, "Settings", "DiscordHide", ""))
    PC_STATS           := Num(IniRead(INI_FILE, "Settings", "PcStats", PC_STATS), 1) != 0
    HOT_C              := Num(IniRead(INI_FILE, "Settings", "HotTemp", HOT_C), HOT_C)
    f := Trim(IniRead(INI_FILE, "Settings", "FightFile", ""))
    if (f = "AOTR-Fight-V3-Fros.txt" && !HasFile(RecPath(f)) && HasFile(RecPath(COMBAT_FILE)))
        f := ""                           ; renamed to "Outskirts Mission.txt" on 2026-11-17
    if (f != "")
        COMBAT_FILE    := f
    MISSION_BUILD      := IniRead(INI_FILE, "Settings", "MissionBuild", MISSION_BUILD)
    if !MISSION_BUILDS.Has(MISSION_BUILD)
        MISSION_BUILD  := "divine"
    LoadMissionBuild()
    GAME_MODE          := IniRead(INI_FILE, "Settings", "Mode", GAME_MODE) = "raid" ? "raid" : "mission"
    ; (2026-12-03: the build window shows at every Start unless "Don't show this again" was ticked -
    ; those answers live in new keys, so the old once-only "yes" doesn't count)
    BUILD_OK["mission"] := Trim(IniRead(INI_FILE, "Settings", "MissionBuildHide", ""))
    BUILD_OK["raid"]   := Trim(IniRead(INI_FILE, "Settings", "RaidBuildHide", ""))
    LoadRaidSet()
    CHEST_TRIES        := Min(10, Max(1, Num(IniRead(INI_FILE, "Settings", "ChestTries", CHEST_TRIES), CHEST_TRIES)))
    ; Auto stop and auto Time Trial were removed (2026-12-03): always off, whatever an old ini says
    STOP_AFTER_GAMES := 0, STOP_AT_ON := false, TT_AUTO := false
    for act in ["start", "pause", "stop", "check", "panel", "hide", "quit"] {
        k := Trim(IniRead(INI_FILE, "Keys", act, KEYS[act]))
        if (k != "")
            KEYS[act] := k
    }
}

; The picked Outskirts build's recording, fight timing and max time (from the ini, else its defaults).
LoadMissionBuild() {
    global COMBAT_FILE, COMBAT_ANCHOR_MS, MISSION_TIMEOUT_MS
    b := MISSION_BUILDS[MISSION_BUILD], bk := b.key
    f := Trim(IniRead(INI_FILE, "Settings", bk "FightFile", ""))
    if (f = "AOTR-Fight-V3-Fros.txt" && !HasFile(RecPath(f)))
        f := ""                           ; renamed to "Outskirts Mission.txt" on 2026-11-17
    COMBAT_FILE        := f != "" ? f : b.file
    COMBAT_ANCHOR_MS   := COMBAT_FILE = b.file ? b.anchor
                        : Num(IniRead(INI_FILE, "Settings", bk "FightStartOffsetMs", b.anchor), b.anchor)
    MISSION_TIMEOUT_MS := Num(IniRead(INI_FILE, "Settings", bk "MissionTimeoutSec", b.limit // 1000), b.limit // 1000) * 1000
}

; The picked raid's difficulty, recording, max time, modifiers, extra keys, skills, round waits and
; replays (from the ini, else its defaults). Female Titan uses the old key names.
LoadRaidSet() {
    global RAID_DIFF, RAID_FILE, RAID_FILE_DEFAULT, RAID_TIMEOUT_MS, RAID_MOD_TARGETS, RAID_OVERTIME_KEYS
        , RAID_ROUND_WAIT, RAID_REPLAY, RAID_SKILLS
    r := RaidSet(), k := r.key
    RAID_DIFF          := r.diff
    RAID_FILE_DEFAULT  := r.file
    f := Trim(IniRead(INI_FILE, "Settings", k "RaidFile", ""))
    RAID_FILE          := f != "" ? f : r.file
    RAID_TIMEOUT_MS    := Num(IniRead(INI_FILE, "Settings", k "RaidTimeoutSec", r.limit // 1000), r.limit // 1000) * 1000
    RAID_MOD_TARGETS   := RaidModsFixed(Trim(IniRead(INI_FILE, "Settings", k "RaidModifiers", r.mods)))
    RAID_OVERTIME_KEYS := Trim(IniRead(INI_FILE, "Settings", k "RaidOvertimeKeys", r.overtime))
    RAID_ROUND_WAIT    := Trim(IniRead(INI_FILE, "Settings", k "RaidRoundWait", r.wait))
    RAID_REPLAY        := Trim(IniRead(INI_FILE, "Settings", k "RaidReplay", r.replay))
    RAID_SKILLS        := Trim(IniRead(INI_FILE, "Settings", k "RaidSkills", r.skills))
    ; the old recording's skills plan / replays (saved in older ini files) -> the December recording's
    if (k = "" && (RAID_SKILLS = "5 > 2! | 1@5, 3@5 | 2!, 1, 3" || RAID_SKILLS = "5 > 2! | 2!@1:15, 1@5, 3@5 | 2!, 1, 3"))
        RAID_SKILLS    := r.skills
    if (k = "" && RAID_REPLAY = "0, 1, 1")
        RAID_REPLAY    := r.replay
    MODS_LOCKED["raid"] := r.locked
}

MissionBuildName() => MISSION_BUILDS[MISSION_BUILD].name
; "Missions  ·  Outskirts  ·  No Divine" (the box, toasts, the build check)
MissionWhere() => Lng("Missions") "  ·  Outskirts  ·  " Lng(MissionBuildName())
; BUILD_ASK key for a mode: the Missions one depends on the picked build. Female Titan No ODDBALL
; uses the same build as with ODDBALL (2026-12-03), so it shows (and remembers) the "raid" one.
BuildKey(mode) => mode = "mission" && MISSION_BUILD != "divine" ? "mission-" MISSION_BUILD
    : mode = "raid" && RaidSet().key != "" && RaidSet().key != "NoOddball" ? "raid-" StrLower(RaidSet().key) : mode
; did they say "Yes, I followed it" to this build id (MissionBuildOk / RaidBuildOk = a comma list)
BuildSaidYes(mode, id) {
    loop parse BUILD_OK[mode], ","
        if (Trim(A_LoopField) = id)
            return true
    return false
}

SaveSettings() {
    IniWrite(REJOIN_EVERY, INI_FILE, "Settings", "RejoinEvery")
    IniWrite(REJOIN_LAST, INI_FILE, "Settings", "RejoinLast")
    IniWrite(MAX_REJOIN_TRIES, INI_FILE, "Settings", "MaxRejoinTries")
    IniWrite(WEBHOOK, INI_FILE, "Settings", "Webhook")
    IniWrite(WEBHOOK_EVERY, INI_FILE, "Settings", "WebhookEvery")
    mbKey := MISSION_BUILDS[MISSION_BUILD].key        ; the picked build's keys ("" = the old names)
    IniWrite(MISSION_BUILD, INI_FILE, "Settings", "MissionBuild")
    IniWrite(COMBAT_ANCHOR_MS, INI_FILE, "Settings", mbKey "FightStartOffsetMs")
    IniWrite(OVERTIME_KEYS, INI_FILE, "Settings", "OvertimeKeys")
    rk := RaidSet().key                               ; the picked raid's keys ("" = the old names)
    IniWrite(RAID_OVERTIME_KEYS, INI_FILE, "Settings", rk "RaidOvertimeKeys")
    IniWrite(LANG, INI_FILE, "Settings", "Language")
    IniWrite(VIP_CODE, INI_FILE, "Settings", "VipCode")
    IniWrite(LOAD_TIMEOUT_MS // 1000, INI_FILE, "Settings", "LoadTimeoutSec")
    IniWrite(MISSION_TIMEOUT_MS // 1000, INI_FILE, "Settings", mbKey "MissionTimeoutSec")
    IniWrite(REJOIN_TIMEOUT_MS // 1000, INI_FILE, "Settings", "RejoinTimeoutSec")
    try IniDelete(INI_FILE, "Settings", "RejoinMode")      ; the old recorded rejoin is gone
    IniWrite(MOD_TARGETS, INI_FILE, "Settings", "Modifiers")
    IniWrite(RAID_MOD_TARGETS, INI_FILE, "Settings", rk "RaidModifiers")
    IniWrite(RAID_NAME, INI_FILE, "Settings", "RaidName")
    IniWrite(RAID_BUILD, INI_FILE, "Settings", "RaidBuild")
    IniWrite(RAID_DIFF, INI_FILE, "Settings", "RaidDifficulty")
    IniWrite(OV_VIEW, INI_FILE, "Settings", "BoxView")
    IniWrite(RUN_ADMIN ? 1 : 0, INI_FILE, "Settings", "RunAsAdmin")
    IniWrite(BOT_TOKEN, INI_FILE, "Settings", "BotToken")
    IniWrite(BOT_CHANNEL, INI_FILE, "Settings", "BotChannel")
    IniWrite(BOT_ON ? 1 : 0, INI_FILE, "Settings", "BotOn")
    IniWrite(STUCK_MS // 1000, INI_FILE, "Settings", "StuckSec")
    IniWrite(WEBHOOK_PICTURE ? 1 : 0, INI_FILE, "Settings", "WebhookPicture")
    IniWrite(DISCORD_HIDE, INI_FILE, "Settings", "DiscordHide")
    IniWrite(PC_STATS ? 1 : 0, INI_FILE, "Settings", "PcStats")
    IniWrite(HOT_C, INI_FILE, "Settings", "HotTemp")
    IniWrite(COMBAT_FILE, INI_FILE, "Settings", mbKey "FightFile")
    IniWrite(GAME_MODE, INI_FILE, "Settings", "Mode")
    IniWrite(BUILD_OK["mission"], INI_FILE, "Settings", "MissionBuildHide")
    IniWrite(BUILD_OK["raid"], INI_FILE, "Settings", "RaidBuildHide")
    try IniDelete(INI_FILE, "Settings", "MissionBuildOk")      ; the old once-only answers
    try IniDelete(INI_FILE, "Settings", "RaidBuildOk")
    IniWrite(RAID_FILE, INI_FILE, "Settings", rk "RaidFile")
    IniWrite(RAID_TIMEOUT_MS // 1000, INI_FILE, "Settings", rk "RaidTimeoutSec")
    IniWrite(CHEST_TRIES, INI_FILE, "Settings", "ChestTries")
    IniWrite(RAID_ROUND_WAIT, INI_FILE, "Settings", rk "RaidRoundWait")
    IniWrite(RAID_REPLAY, INI_FILE, "Settings", rk "RaidReplay")
    IniWrite(RAID_SKILLS, INI_FILE, "Settings", rk "RaidSkills")
    for act, k in KEYS
        IniWrite(k, INI_FILE, "Keys", act)
}

; ---------------------------- CONTROL PANEL (F10) ---------------------------
; Matte dark window: a sidebar with icons on the left, rounded cards on the right, one accent colour.
; Everything round (cards, buttons, toggles, tick boxes, steppers, keycaps) is drawn with GDI+
; into bitmaps at the screen's real pixel size, so it stays sharp at 125% / 150% scaling.
; One big background picture holds the static parts; each clickable thing is its own small
; picture that is redrawn when the mouse is over it. Changes save by themselves.

ShowSettings(*) {
    PanelOpen("w" UI_W " h" UI_H)
    SetTimer(UIHoverTick, 120)
}

; Build (first time), fill and show the window. --shot opens it the same way, off screen.
PanelOpen(showOpts) {
    global SG
    if !SG
        BuildPanel()
    FillSettings()
    UIShowPage(UI.page = "" ? "home" : UI.page)
    SG.Show(showOpts)
    UpdatePanel()                         ; now that it's visible: paint Home's live parts at once
}

BuildPanel() {
    global SG
    static hooked := false
    Critical                       ; timers wait until every control exists
    SG := Gui("+AlwaysOnTop -MaximizeBox", APP_NAME)
    SetDuckIcon(SG.Hwnd)
    SG.BackColor := U_BASE
    SG.MarginX := 0
    SG.MarginY := 0
    SG.OnEvent("Close", (*) => SG.Hide())
    ; dark title bar in the window colour
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SG.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SG.Hwnd, "Int", 35, "Int*", 0x0E0E0F, "Int", 4)
    ; the pressed look: mouse button down / up on a button (called before anything else sees it)
    if !hooked {
        hooked := true
        OnMessage(0x201, UIMouseDown, -1), OnMessage(0x203, UIMouseDown, -1), OnMessage(0x202, UIMouseUp, -1)
    }

    ; the background picture (sidebar, cards, boxes, headings are drawn into it per page).
    ; WS_CLIPSIBLINGS so redrawing it never paints over the controls that sit on it.
    UI.bg := SG.Add("Text", Format("x0 y0 w{} h{} +0xE +0x4000000", UI_W, UI_H))

    ; ---- sidebar
    y := 86
    for item in UI_PAGES {
        UINav(item[1], Lng(item[2]), item[3], y)
        y += 41
    }
    ; what it's doing: a small status pill (dot + state) and the mode beside it
    ; (the keys are not repeated down here: they sit on the Home buttons and the Keys page)
    UI.stamp := SG.Add("Text", Format("x20 y{} w{} h24 +0xE", UI_H - 49, UI_SIDE - 40))

    ; ---- page header
    UI.title := UITxt("", UI_CX, 18, 340, 40, "", 19, U_TEXT, F_HEAD, "+0x200")
    UI.sub := UITxt("", UI_CX, 58, UI_CW - 240, 32, "", 9.5, U_MUTE)

    BuildHome()
    BuildMissionsPage()
    BuildRaidsPage()
    BuildRejoinPage()
    BuildDiscordPage()
    BuildRemotePage()
    BuildTimersPage()
    BuildKeysPage()
    BuildLanguagePage()
    ; the tabs under the title of Farm Setup and Discord (each tab is its own page)
    for grp, tabs in UI_TABS
        for tb in tabs
            UITabStrip(tb[1], tabs)

    ; ---- the status line at the bottom: a small dot (green saved, yellow busy, red problem,
    ; grey nothing to say) and one sentence
    UI.msgBar := SG.Add("Text", Format("x{} y{} w10 h10 +0xE", UI_CX + 2, UI_H - 30))
    SGC["Msg"] := UITxt("", UI_CX + 18, UI_H - 38, UI_CW - 18, 26, "", 9, U_MUTE, "Segoe UI", "+0x200")

    ; the background goes to the very back
    DllCall("SetWindowPos", "Ptr", UI.bg.Hwnd, "Ptr", 1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

BuildHome() {
    pg := "home"
    L := UI_CX + 24, R := UI_CX + UI_CW - 24
    UI.homeBase := Map(), UI.homeDeco := [], UI.homeChips := [], UI.homeTabs := []
    UI.guide := UI.shot ? "closed" : IniRead(INI_FILE, "Settings", "HomeGuide", "closed")
    ; the ACTIVE mode - what Start farms. Setting each one up is on Farm Setup.
    UIDeco(pg, "label", R - 220, 10, 220, 20, {txt: Lng("Active mode"), px: 11.5, hex: U_MUTE, face: "Segoe UI Semibold", align: 2})
    UIRadio(pg, R, 52, [["Missions", () => UI.mode = "mission", (*) => (UI.mode := "mission")]
                      , ["Raids", () => UI.mode = "raid", (*) => (UI.mode := "raid")]])
    ; first time? a quick guide that folds open (X = gone for good; the full tour stays on the App page)
    UI.guideCard := UIDeco(pg, "card", UI_CX, 92, UI_CW, 36)
    UI.guideHead := UICtl(pg, UI_CX + 1, 94, UI_CW - 47, 33, {kind: "guide"}, UIGuideToggle)
    UI.guideX := UICtl(pg, UI_CX + UI_CW - 42, 94, 33, 33, {kind: "icon", icon: Chr(0xE711), tip: Lng("Hide this guide for good")}, UIGuideClose)
    UI.guideBody := P(pg, SG.Add("Text", Format("x{} y{} w{} h{} +0xE", L, 134, R - L - 160, 92)))
    UI.guideTour := UIButton(pg, R - 150, 192, 150, 32, "Full tour", "link", (*) => Tour(), Chr(0xE897))
    UIGuideDraw()
    ; card 1: the state + what it farms; then what's armed (idle) or the live numbers (running); the buttons
    UI.homeDeco.Push(HomeCard(UICard(pg, 92, 196)))
    UI.homeTop := HomeAt(P(pg, SG.Add("Text", Format("x{} y{} w{} h{} +0xE", L, 106, R - L, 30))))
    cw := (R - L - 20) // 3
    for i, id in ["mode", "target", "rec"]
        UI.homeChips.Push(HomeAt(UICtl(pg, L + (i - 1) * (cw + 10), 148, cw, 62, {kind: "pre", id: id, sig: ""}, UIPreClick.Bind(id))))
    UI.homeRun := HomeAt(P(pg, SG.Add("Text", Format("x{} y{} w{} h{} +0xE", L, 146, R - L, 66))))
    UI.mainBtn := HomeAt(UIButton(pg, L, 228, 224, 42, "Start farming", "ink", PanelMain, ICO.play, "start"))
    stopBtn := HomeAt(UIButton(pg, L + 236, 228, 150, 42, "Stop", "link", (*) => StopMacro(), ICO.stop, "stop"))
    UIGateOn(stopBtn, () => !G.running, () => Lng("It isn't farming right now."))
    UI.visBtn := HomeAt(UIButton(pg, L + 398, 228, R - L - 398, 42, "Vision check", "link", PanelTest, ICO.eye, "check"))
    UI.btn[UI.visBtn.Hwnd].tip := Lng("Previews what the bot detects on screen right now.")
    ; card 2: Live Log | Rewards (Reset stats sits with the rewards)
    c2 := HomeCard(UICard(pg, 300, 328)), c2.stretch := true, UI.homeDeco.Push(c2)
    tabX := L - 10
    for it in [["log", "Live Log"], ["rew", "Rewards"]] {
        tw := GpTextW(OVMeasure(), Lng(it[2]), 15, F_UI) + 26
        te := {kind: "tab", text: Lng(it[2]), px: 15, sel: ((id) => UI.homeTab = id).Bind(it[1])}
        UI.homeTabs.Push(HomeAt(UICtl(pg, tabX, 310, tw, 34, te, UIHomeTab.Bind(it[1]))))
        tabX += tw + 2
    }
    UI.resetBtn := HomeAt(UIButton(pg, R - 200, 311, 200, 32, "Reset stats", "link", PanelReset, Chr(0xE72C)))
    ; WS_CLIPSIBLINGS: the picture never paints over the buttons near it
    UI.homeBox := HomeAt(P(pg, SG.Add("Text", Format("x{} y{} w{} h{} +0xE +0x4000000", L, 354, R - L, 262))), true)
    UIHomeLayout()
}

; Home keeps where each thing sits with no guide (HomeAt / HomeCard); UIHomeLayout moves it all down under the
; guide (folded 48 px, open 148 px) and the bottom card gets shorter instead of running off the window.
HomeAt(ctl, stretch := false) {
    ctl.GetPos(&x, &y, &w, &h)
    UI.homeBase[ctl.Hwnd] := {ctl: ctl, x: x, y: y, w: w, h: h, stretch: stretch}
    return ctl
}
HomeCard(d) => (d.by := d.y, d.bh := d.h, d.stretch := false, d)

UIHomeLayout() {
    dy := UI.guide = "gone" ? 0 : UI.guide = "open" ? 148 : 48
    UI.guideCard.t := UI.guide = "gone" ? "none" : "card"
    UI.guideCard.h := UI.guide = "open" ? 136 : 36
    for d in UI.homeDeco
        d.y := d.by + dy, d.h := d.stretch ? d.bh - dy : d.bh
    for , b in UI.homeBase
        b.ctl.Move(b.x, b.y + dy, b.w, b.stretch ? b.h - dy : b.h)
    UI.homeDy := dy
    UI.homeBoxH := 262 - dy
}

; What shows on Home right now: the pre-flight cards (idle) or the live numbers (running), the guide's
; parts, and Reset stats (Rewards tab only).
UIHomeVis() {
    if (UI.page != "home" || !UI.homeTop)
        return
    run := G.running
    for ctl in UI.homeChips
        UIVis(ctl, !run)
    UIVis(UI.homeRun, run)
    UIVis(UI.guideHead, UI.guide != "gone"), UIVis(UI.guideX, UI.guide != "gone")
    UIVis(UI.guideBody, UI.guide = "open"), UIVis(UI.guideTour, UI.guide = "open")
    UIVis(UI.resetBtn, UI.homeTab = "rew")
}

UIVis(ctl, on) {
    if (ctl && ctl.Visible != on)
        ctl.Visible := on
}

UIGuideToggle(*) {
    UI.guide := UI.guide = "open" ? "closed" : "open"
    UIHomeRelayout()
}

UIGuideClose(*) {
    UI.guide := "gone"
    TipHide()
    UIHomeRelayout()
    SetMsg("Guide hidden. The full tour is on the App page.", true, C_MUTED)
}

UIHomeRelayout() {
    if !UI.shot
        try IniWrite(UI.guide, INI_FILE, "Settings", "HomeGuide")
    DllCall("SendMessage", "Ptr", SG.Hwnd, "UInt", 0xB, "Ptr", 0, "Ptr", 0)       ; no flicker while things move
    UIHomeLayout()
    UIHomeVis()
    UIRenderBg("home")
    UIPaint(UI.btn[UI.guideHead.Hwnd], false)
    DllCall("SendMessage", "Ptr", SG.Hwnd, "UInt", 0xB, "Ptr", 1, "Ptr", 0)
    DllCall("RedrawWindow", "Ptr", SG.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x185)
    UpdatePanel()
}

; The guide's 4 steps (one line each).
UIGuideDraw() {
    w := UI_CW - 48 - 160, h := 92
    c := GpCanvas(w, h, U_SURF)
    steps := ["Open AOTR in Roblox - fullscreen, game language English."
            , "Pick Missions or Raids under Active mode, top right."
            , "Check the 3 cards below - orange means fix it first."
            , "Press Start farming, then keep your hands off."]
    for i, s in steps {
        y := 2 + (i - 1) * 23
        GpDot(c, 10, y + 10, 9, U_TINT)
        GpText(c, String(i), 1, y, 18, 20, 10.5, U_TINTT, F_UI, 1)
        GpText(c, Lng(s), 28, y, w - 28, 20, 12.5, U_BODY, "Segoe UI", 0)
    }
    UISetPic(UI.guideBody, GpDone(c))
}

UIHomeTab(id, *) {
    UI.homeTab := id
    for ctl in UI.homeTabs
        UIPaint(UI.btn[ctl.Hwnd], UI.hover = ctl.Hwnd)
    UIHomeVis()
    UIHomeBox()
}

; A pre-flight card was clicked: go to where that is set up.
UIPreClick(id, *) => UIShowPage(GAME_MODE = "raid" ? "raids" : "missions")

; What a pre-flight card says: {label, value, detail, st: "" | "ok" | "warn"}
PreInfo(id) {
    raid := GAME_MODE = "raid"
    if (id = "mode") {
        n := 0
        try n := ModList(GAME_MODE).Length
        return {label: Lng("Mode"), value: Lng(raid ? "Raids" : "Missions"), detail: Lng("{1} modifiers ticked", n), st: ""}
    }
    if (id = "target") {
        if !raid
            return {label: Lng("Target"), value: "Outskirts", detail: Lng(MissionBuildName()), st: ""}
        bld := RAIDS.Has(RAID_NAME) && RAIDS[RAID_NAME].HasOwnProp("nooddball") ? (RaidSet().key = "NoOddball" ? "No ODDBALL" : "ODDBALL") "  ·  " : ""
        return {label: Lng("Target"), value: StrTitle(RAID_NAME), detail: bld StrTitle(RAID_DIFF), st: ""}
    }
    f := RecPath(raid ? RAID_FILE : COMBAT_FILE)
    SplitPath(f, &nm)
    if !HasFile(f)
        return {label: Lng("Recording"), value: nm, detail: Lng("File missing - pick it again"), st: "warn"}
    if !RecOk(raid)
        return {label: Lng("Recording"), value: nm, detail: Lng("Can't read it - pick another"), st: "warn"}
    custom := raid ? RaidCustom() : COMBAT_FILE != MISSION_BUILDS[MISSION_BUILD].file
    return {label: Lng("Recording"), value: nm, detail: Lng(custom ? "Custom recording" : "Original recording"), st: "ok"}
}

; Can the picked raid recording be read (rounds found)? Remembered per file + time it was saved.
RecOk(raid) {
    static cache := Map()
    if !raid
        return true
    f := RecPath(RAID_FILE)
    fx := FileExist(f) ? f : f ".lock"
    try stamp := FileGetTime(fx)
    catch
        return false
    key := fx "|" stamp
    if !cache.Has(key) {
        ok := false
        try {
            LoadRaid(RAID_FILE)
            ok := true
        }
        cache[key] := ok
    }
    return cache[key]
}

; "Colossal Titan  ·  Aberrant" / "Outskirts  ·  Divine"
TargetText(mode := "") {
    mode := mode = "" ? GAME_MODE : mode
    if (mode = "raid")
        return RaidTitle() "  ·  " StrTitle(RAID_DIFF)
    return "Outskirts  ·  " Lng(MissionBuildName())
}

; Redraw a pre-flight card when what it says changed.
UIPreRepaint() {
    for ctl in UI.homeChips {
        e := UI.btn[ctl.Hwnd], inf := PreInfo(e.id)
        s := inf.label "|" inf.value "|" inf.detail "|" inf.st
        if (s != e.sig) {
            e.sig := s
            UIPaint(e, UI.hover = ctl.Hwnd)
        }
    }
}

; Something for Home's Live Log (start, pause, each game, rejoins, problems).
HomeLog(text, kind := "info") {
    HLOG.items.InsertAt(1, {t: FormatTime(, "h:mm tt"), text: text, kind: kind})
    if (HLOG.items.Length > 30)
        HLOG.items.Pop()
    HLOG.seq++
}

; Reset stats: the first click asks (the button says "Click again to reset" for 3 seconds),
; the second one does it - so one stray click can't wipe your numbers.
PanelReset(*) {
    if (UI.resetArm && A_TickCount - UI.resetArm < 3000) {
        UI.resetArm := 0
        SetTimer(PanelResetDisarm, 0)
        ResetStats()
        UIBtnText(UI.resetBtn, "Reset stats")
        UpdatePanel()
        SetMsg("Stats reset. Games, wins and rewards start from 0.")
        return
    }
    UI.resetArm := A_TickCount
    UIBtnText(UI.resetBtn, "Click again to reset")
    SetTimer(PanelResetDisarm, -3000)
}

PanelResetDisarm() {
    UI.resetArm := 0
    try UIBtnText(UI.resetBtn, "Reset stats")
}

; The bottom card of Home, drawn as one picture: the Live Log (newest first) or the rewards since
; Start. Only redrawn when something on it changed.
UIHomeBox() {
    static lastSig := ""
    if !UI.homeBox
        return
    w := UI_CW - 48, h := UI.homeBoxH
    if (UI.homeTab = "rew") {
        items := RewardItems()
        none := G.missions = 0 || !items.Length
        sig := UI.homeBox.Hwnd "|rew|" h (none ? "|none|" : "|") CurLang()
        est := false
        for it in items {
            sig .= "|" it[1] it[2]
            est := est || SubStr(it[2], 1, 1) = "~"
        }
        if (sig = lastSig)
            return
        lastSig := sig
        c := GpCanvas(w, h, U_SURF)
        if none
            GpText(c, Lng("Rewards show up here after the first game."), 0, 4, w, 22, 12.5, U_MUTE, "Segoe UI", 0)
        else {
            if est
                GpText(c, Lng("~ = some amounts couldn't be read, so they're estimated"), 0, h - 20, w, 20, 11, U_MUTE, "Segoe UI", 2)
            GpRewardGrid(c, items, 0, 2, w, 3, 26, 13, 28)
        }
        UISetPic(UI.homeBox, GpDone(c))
        return
    }
    sig := UI.homeBox.Hwnd "|log|" h "|" HLOG.seq "|" CurLang()
    if (sig = lastSig)
        return
    lastSig := sig
    c := GpCanvas(w, h, U_SURF)
    if !HLOG.items.Length {
        GpText(c, Chr(0xE81C), 0, 4, 18, 22, 11, U_MUTE, "Segoe MDL2 Assets", 0)
        GpText(c, Lng("Run events and errors will appear here once you start"), 24, 4, w - 24, 22, 12.5, U_MUTE, "Segoe UI", 0)
    } else {
        rowH := 25
        loop Min(HLOG.items.Length, h // rowH) {
            it := HLOG.items[A_Index], y := (A_Index - 1) * rowH
            kc := it.kind = "good" ? C_GOOD : it.kind = "bad" ? C_BAD : it.kind = "warn" ? C_AMBER : U_MUTE
            GpText(c, it.t, 0, y, 62, rowH, 10.5, U_MUTE, F_NUM, 0)
            GpDot(c, 70, y + rowH / 2, 3.5, kc)
            GpText(c, it.text, 82, y, w - 82, rowH, 12.5, A_Index = 1 ? U_TEXT : U_BODY, "Segoe UI", 0)
        }
    }
    UISetPic(UI.homeBox, GpDone(c))
}

BuildRejoinPage() {
    pg := "rejoin"
    L := UI_CX + 24, R := UI_CX + UI_CW - 24
    ; 1. rejoin now and then: a switch, how many games, and a picture of what that means
    UICard(pg, 92, 230)
    UIRow(pg, 92, "Rejoin now and then", "Leaves the game and joins a new one after some games.")
    UIRadio(pg, R, 92 + UI_ROW // 2, [["Yes", () => UI.rjOn, (*) => (UI.rjOn := true)]
                                    , ["No", () => !UI.rjOn, (*) => (UI.rjOn := false)]])
    UIDeco(pg, "line", L, 168, R - L, 1)
    UIRow(pg, 168, "Rejoin after", "How many games it plays before it rejoins.")
    UIStepper(pg, R, 168 + UI_ROW // 2, "RejoinEvery", 1, 1, 999)
    UI.rjPic := P(pg, SG.Add("Text", Format("x{} y{} w{} h{} +0xE", L, 246, R - L, 66)))
    ; try it: top right, like the build button on the Missions page
    UIButton(pg, UI_CX + UI_CW + 8 - 212, 18, 212, 36, "Test a rejoin now", "ghost", RejoinNow, Chr(0xE72C))
    ; 2. your VIP server (+5% luck)
    y0 := 334
    UICard(pg, y0, UI_ROW)
    UIRow(pg, y0, "VIP server code", "When it joins back, it types this in VIP SERVERS for +5% luck.", 360, UI_ROW, "Empty = normal servers.")
    SGC["Vip"] := UIField(pg, R - 170, y0 + UI_ROW // 2 - 16, 170, "Center Limit32", 11, F_NUM)
}

BuildDiscordPage() {
    pg := "discord"
    L := UI_CX + 24, R := UI_CX + UI_CW - 24
    UICard(pg, 92, 160)
    UILabel(pg, L, 106, 300, 24, "Discord link", 16, U_TEXT)
    UIButton(pg, R - 240, 100, 240, 32, "How do I get this link?", "link", (*) => HookHelp(), Chr(0xE897))
    SGC["HookDesc"] := UITxt(pg, L, 132, R - L, 18, "Paste your Discord webhook link here. It stays hidden as dots.", 9, U_MUTE)
    SGC["Webhook"] := UIField(pg, L, 158, R - L - 90, "Password", 10, "Segoe UI Semibold", () => UI.hookBad)
    UI.hookBtn := UIButton(pg, R - 80, 158, 80, 32, "Show", "link", UIToggleHook)
    UIButton(pg, L, 202, 236, 36, "Copy from InformaalTask", "ghost", UseInformaalWebhook, Chr(0xE8C8))
    UI.testBtn := UIButton(pg, L + 248, 202, 220, 36, "Send a test message", "ghost", TestPing, Chr(0xE724))
    UIGateOn(UI.testBtn, () => Trim(SGC["Webhook"].Value) = "", () => Lng("Paste your Discord link first."))
    t := UICardRows(pg, 264, 4)
    UIRow(pg, t[1], "Message me every", "Get an update after this many games.", 380, UI_ROW, "0 = no updates. If it gets stuck you always get a message.")
    UIStepper(pg, R, t[1] + UI_ROW // 2, "WebhookEvery", 1, 0, 100)
    UIRow(pg, t[2], "Add a picture", "Updates show the results screen.")
    UIRadio(pg, R, t[2] + UI_ROW // 2, [["Yes", () => UI.pic, (*) => (UI.pic := true)], ["No", () => !UI.pic, (*) => (UI.pic := false)]])
    UIRow(pg, t[3], "What updates show", "Untick what you don't need and see how the message will look.", 370)
    UIButton(pg, R - 190, t[3] + UI_ROW // 2 - 18, 190, 36, "Choose + preview", "soft", (*) => DiscordLook(), Chr(0xE7B3))
    UIRow(pg, t[4], "Warn when hotter than", "Sends a message if the CPU or GPU goes over this, in °C. 0 = off.")
    UIStepper(pg, R, t[4] + UI_ROW // 2, "HotC", 5, 0, 110)
}

BuildRemotePage() {
    pg := "remote"
    L := UI_CX + 24, R := UI_CX + UI_CW - 24
    UICard(pg, 92, 212)
    UILabel(pg, L, 106, 300, 24, "Bot token", 16, U_TEXT)
    UIButton(pg, R - 240, 100, 240, 32, "How do I set this up?", "link", (*) => BotGuide(), Chr(0xE897))
    UITxt(pg, L, 132, R - L, 18, "From discord.com/developers - your app - Bot - Reset Token. Stays hidden as dots.", 9, U_MUTE)
    SGC["BotToken"] := UIField(pg, L, 156, R - L - 90, "Password")
    UI.botBtn := UIButton(pg, R - 80, 156, 80, 32, "Show", "link", UIToggleBot)
    UILabel(pg, L, 202, 300, 24, "Channel ID", 16, U_TEXT)
    UITxt(pg, L, 228, R - L, 18, "Discord settings - Advanced - Developer Mode on. Then right-click the channel - Copy Channel ID.", 9, U_MUTE)
    SGC["BotChannel"] := UIField(pg, L, 254, R - L - 216, "", 11, F_NUM)
    UI.botTestBtn := UIButton(pg, R - 200, 252, 200, 36, "Test the bot", "ghost", BotTest, Chr(0xE724))
    UIGateOn(UI.botTestBtn, () => Trim(SGC["BotToken"].Value) = "" || Trim(SGC["BotChannel"].Value) = ""
        , () => Lng("Fill in the bot token and the channel ID first."))
    t := UICardRows(pg, 316, 1)
    UIRow(pg, t[1], "Listen for commands", "Checks the channel every second.", 380, UI_ROW, "Anyone who can type there can control it - use a private channel.")
    UIRadio(pg, R, t[1] + UI_ROW // 2, [["Yes", () => UI.botOn, (*) => (UI.botOn := true)], ["No", () => !UI.botOn, (*) => (UI.botOn := false)]])
    ; the commands, and how the bot is doing right now
    UICard(pg, 404, 150)
    UILabel(pg, L, 416, 200, 24, "Commands", 16, U_TEXT)
    BOT.shown := ""
    SGC["BotState"] := UITxt(pg, L + 200, 418, R - L - 200, 20, "", 9, U_MUTE, "Segoe UI", "Right")
    cmds := [["!start", "start farming"], ["!pause", "pause"], ["!resume", "go on after a pause"], ["!stop", "stop farming"]
           , ["!rejoin", "rejoin after this game"], ["!status", "numbers + a picture"], ["!shot", "a picture of the screen"], ["!help", "this list"]
           , ["!switch", "switch raid / mission"], ["!reset", "reset the stats"]]
    cw := (R - L) // 2
    for i, cm in cmds {
        x := L + Mod(i - 1, 2) * cw, y := 446 + ((i - 1) // 2) * 21
        UITxt(pg, x, y, 72, 20, cm[1], 10, U_TEXT, F_NUM)
        UITxt(pg, x + 74, y + 1, cw - 82, 20, Lng(cm[2]), 9, U_BODY)
    }
}

UIToggleBot(*) {
    UI.botShown := !UI.botShown
    UIBotMask()
}

UIBotMask() {
    SendMessage(0xCC, UI.botShown ? 0 : 0x25CF, 0, SGC["BotToken"])
    SGC["BotToken"].Redraw()
    UIBtnText(UI.botBtn, UI.botShown ? "Hide" : "Show")
}

; Turned on "Run as administrator": offer to start again as admin right away.
AskAdmin() {
    if (A_IsAdmin || !RUN_ADMIN)
        return
    if G.running {
        SetMsg("Saved. It starts as admin the next time you open it.")
        return
    }
    if (MsgBox(StrReplace(Lng("Start AOTR Farm again as administrator now?"), "AOTR Farm", APP_NAME), APP_NAME, "YesNo Iconi Owner" (SG ? SG.Hwnd : 0)) != "Yes") {
        SetMsg("Saved. It starts as admin the next time you open it.")
        return
    }
    try {
        Run('*RunAs "' A_AhkPath '" /restart "' A_ScriptFullPath '"')
        ExitApp
    } catch
        SetMsg("Windows didn't allow it - it keeps running without admin.", false)
}

BuildMissionsPage() {
    pg := "missions"
    R := UI_CX + UI_CW - 24
    ; Fight timing only matters for a recording that isn't the one Duck came with, so the row is only
    ; there while one is picked (Choose file / Original redraw the page)
    UI.fightRow := COMBAT_FILE != MISSION_BUILDS[MISSION_BUILD].file
    nr := UI.fightRow ? 5 : 4
    t := UICardRows(pg, 92, nr)
    UIRow(pg, t[1], "Which build", "Divine = Blood Awakening + Divine Decree.", 350, UI_ROW, "No Divine = no Divine perks, no Legendary memories.")
    UIRadio(pg, R, t[1] + UI_ROW // 2, [["Divine", () => UI.mbuild = "divine", (*) => (UI.mbuild := "divine")]
        , ["No Divine", () => UI.mbuild = "nodivine", (*) => (UI.mbuild := "nodivine")]])
    SGC["FightName"] := UIRow(pg, t[2], "Mission recording", "", 296, UI_ROW, "Or pick someone else's InformaalTask .txt.")
    UIButton(pg, R - 140, t[2] + UI_ROW // 2 - 18, 140, 36, "Choose file", "ghost", PickFight, Chr(0xE8E5))
    orig := UIButton(pg, R - 140 - 10 - 116, t[2] + UI_ROW // 2 - 18, 116, 36, "Original", "ghost", UseOriginalFight, Chr(0xE7A7))
    UIGateOn(orig, () => COMBAT_FILE = MISSION_BUILDS[MISSION_BUILD].file, () => Lng("Already using the original recording."))
    i := 3
    if UI.fightRow {
        UIRow(pg, t[i], "Fight timing", "Fight starts too late? Press +.  Too early? Press −.  (in seconds)")
        UIStepper(pg, R, t[i] + UI_ROW // 2, "Anchor", 0.5, 0, 120, 64, 1)
        i++
    }
    UIRow(pg, t[i], "Max time for one game", "", 380, UI_ROW, "", true)
    UI.mtPic := P(pg, SG.Add("Text", Format("x{} y{} w{} h{} +0xE", UI_CX + 24, t[i] + 35, 400, 34)))   ; game starts -- 3:00 --> rejoins
    UIStepper(pg, R, t[i] + UI_ROW // 2, "MissionT", 15, 30, 3600, 64, -1)
    i++
    UIRow(pg, t[i], "Extra keys at the end", "If the recording ends first, these keys get pressed again and again.", 390, UI_ROW, "Like 3,2,1. Empty = just wait.")
    SGC["Overtime"] := UIField(pg, R - 140, t[i] + UI_ROW // 2 - 16, 140, "Center", 11, F_UI)
    SendMessage(0x1501, 1, StrPtr(Lng("Empty = just wait")), SGC["Overtime"])     ; grey hint while it's empty
    UIModsCard(pg, 92 + nr * UI_ROW + 12, UI.mods, ["NIGHTMARE", "ODDBALL", "INJURY PRONE", "CHRONIC INJURIES", "FOG"
        , "GLASS CANNON", "TIME TRIAL", "NO MEMORIES", "FATIGUE", "EVOLUTION"], "Outskirts modifiers", "mission", 4)
    ; orange and named after the build, so people find it again after skipping the build window
    UIButton(pg, UI_CX + UI_CW + 8 - 270, 18, 270, 36, Lng("See the {1} build", "Outskirts"), "soft", (*) => BuildAsk("mission"), Chr(0xE8A3))
}

BuildRaidsPage() {
    pg := "raids"
    R := UI_CX + UI_CW - 24
    if !UI.HasOwnProp("rbuild")                 ; (the panel is built before FillSettings runs)
        UI.rbuild := RAID_BUILD
    ; Female Titan has a "Which build" row (ODDBALL / No ODDBALL, each its own recording and settings).
    ; Its 6 rows are a bit shorter (68 instead of 76), so the modifiers still fit above the status line.
    fem := RAIDS[RAID_NAME].HasOwnProp("nooddball")
    nr := fem ? 6 : 5, rh := fem ? 68 : UI_ROW, mid := rh // 2
    t := UICardRows(pg, 92, nr, 0, rh)
    UIRow(pg, t[1], "Which raid", "Female Titan on FREEDOM, Colossal Titan on ABERRANT.", 330, rh)
    UIRadio(pg, R, t[1] + mid, [["Female", () => UI.raid = "FEMALE TITAN", (*) => (UI.raid := "FEMALE TITAN")]
        , ["Colossal", () => UI.raid = "COLOSSAL TITAN", (*) => (UI.raid := "COLOSSAL TITAN")]])
    i := 2
    if fem {
        UIRow(pg, t[i], "Which build", "With ODDBALL ticked or without.", 330, rh)
        UIRadio(pg, R, t[i] + mid, [["ODDBALL", () => UI.rbuild = "oddball", (*) => (UI.rbuild := "oddball")]
            , ["No ODDBALL", () => UI.rbuild = "nooddball", (*) => (UI.rbuild := "nooddball")]])
        i++
    }
    SGC["RaidName"] := UIRow(pg, t[i], "Raid recording", "", 296, rh, Lng("Press {1} at each cutscene while recording.", StrUpper(RAID_SKIP_KEY)))
    UIButton(pg, R - 140, t[i] + mid - 18, 140, 36, "Choose file", "ghost", PickRaid, Chr(0xE8E5))
    orig := UIButton(pg, R - 140 - 10 - 116, t[i] + mid - 18, 116, 36, "Original", "ghost", UseOriginalRaid, Chr(0xE7A7))
    UIGateOn(orig, () => RAID_FILE = RAID_FILE_DEFAULT, () => Lng("Already using the original recording."))
    i++
    UIRow(pg, t[i], "Max time for one raid", "", 380, rh, "", true)
    UI.rtPic := P(pg, SG.Add("Text", Format("x{} y{} w{} h{} +0xE", UI_CX + 24, t[i] + rh - 38, 400, 34)))   ; raid starts -- 2:15 --> rejoins
    UIStepper(pg, R, t[i] + mid, "RaidT", 15, 60, 3600, 64, -1)
    i++
    UIRow(pg, t[i], "Extra keys at the end", "If the recording ends first, these keys get pressed again and again.", 390, rh, "Like 3,2,1. Empty = just wait.")
    SGC["RaidOvertime"] := UIField(pg, R - 140, t[i] + mid - 16, 140, "Center", 11, F_UI)
    SendMessage(0x1501, 1, StrPtr(Lng("Empty = just wait")), SGC["RaidOvertime"])
    i++
    UIRow(pg, t[i], "Chest tries", "If a chest didn't open, it presses OPEN again.", 380, rh, "Slow PC or low FPS? Go higher.")
    UIStepper(pg, R, t[i] + mid, "ChestTries", 1, 1, 10)
    rs := RaidSet()
    UIModsCard(pg, 92 + nr * rh + 12, UI.rmods, rs.order, rs.name " modifiers", "raid", 4)
    UIButton(pg, UI_CX + UI_CW + 8 - 270, 18, 270, 36, Lng("See the {1} build", rs.name), "soft", (*) => BuildAsk("raid"), Chr(0xE8A3))
}

; A card of modifier tick boxes (3 per row). chips = the Map they read and write.
; Locked ones (always on in FREEDOM) show a grey tick with a lock and can't be clicked.
UIModsCard(pg, y0, chips, order, title, mode, cols := 3) {
    L := UI_CX + 24, R := UI_CX + UI_CW - 24
    names := []
    for n in order                    ; raids: every one in the raid's list (no pattern = read by text)
        if (MOD_LABELS.Has(n) || ModLocked(n, mode) || mode = "raid")
            names.Push(n)
    anyLocked := false
    for n in names
        anyLocked := anyLocked || ModLocked(n, mode)
    lockTxt := anyLocked ? Lng("Locked = always on in FREEDOM.") : ""
    nRows := (names.Length + cols - 1) // cols
    tight := nRows > 3           ; Colossal Titan's 14: 4 rows - closer together so it fits above the status line
    pitch := tight ? 26 : 34
    chipH := tight ? 24 : 32
    compact := cols > 3          ; Missions page (5 rows above it): both notes go top-right so it all fits
    chipTop := compact ? (tight ? 40 : 44) : 66
    UICard(pg, y0, chipTop + nRows * pitch + (compact ? 6 : 14))
    UILabel(pg, L, y0 + (compact ? 10 : 14), 280, 24, title, 16, U_TEXT)
    if compact {
        UITxt(pg, L + 240, y0 + 6, R - L - 240, 18, Lng("Ticked before every run. Never unticked."), 9, U_MUTE, "Segoe UI", "Right +0x200")
        UITxt(pg, L + 240, y0 + 23, R - L - 240, 18, lockTxt, 9, U_MUTE, "Segoe UI", "Right +0x200")
    } else {
        UITxt(pg, L + 280, y0 + 16, R - L - 280, 20, lockTxt, 9, U_MUTE, "Segoe UI", "Right +0x200")
        UITxt(pg, L, y0 + 40, R - L, 18, Lng("Ticked before every run. Never unticked."), 9, U_MUTE)
    }
    ; column widths: equal, or (4+ columns) as wide as the longest name in each column needs
    cws := [], need := 0
    loop cols {
        col := A_Index, longest := 0
        for i, n in names
            if (Mod(i - 1, cols) = col - 1)
                longest := Max(longest, StrLen(n) + (ModLocked(n, mode) ? 3 : 0))
        cws.Push(compact ? longest * 8 + 46 : 1), need += cws[col]
    }
    cxs := [], cx := L
    for col, cwv in cws
        cws[col] := (R - L) * cwv // need, cxs.Push(cx), cx += cws[col]
    for i, n in names {
        col := Mod(i - 1, cols) + 1
        x := cxs[col], y := y0 + chipTop + ((i - 1) // cols) * pitch, cw := cws[col]
        if ModLocked(n, mode) {
            UIChip(pg, x, y, cw - 8, StrTitle(n), () => true, "", chipH, true)
            continue
        }
        if (mode = "raid" && RaidSet().HasOwnProp("must") && HasVal(RaidSet().must, n)) {
            chips[n] := true                  ; the ODDBALL build: Oddball is always ticked
            UIChip(pg, x, y, cw - 8, StrTitle(n), () => true
                , (*) => SetMsg(Lng("{1} is always ticked in this build.", StrTitle(n)), true, C_MUTED), chipH)
            continue
        }
        chips[n] := false
        UIChip(pg, x, y, cw - 8, StrTitle(n)
            , ((m, k) => m[k]).Bind(chips, n), ((m, k, *) => m[k] := !m[k]).Bind(chips, n), chipH)
    }
}

BuildTimersPage() {
    pg := "timeouts"
    L := UI_CX + 24, R := UI_CX + UI_CW - 22
    rows := [["Loading a game", "After it presses Retry, it waits this long for the game to start.", "LoadT", 10, 10]
           , ["Joining back", "How long one whole rejoin may take.", "RejoinT", 30, 30]
           , ["Stuck screen", "While joining back: how long one screen may stay the same.", "StuckT", 10, 20]]
    UICard(pg, 92, rows.Length * 128)
    UI.timerPics := []
    for i, row in rows {
        top := 92 + (i - 1) * 128
        if (i > 1)
            UIDeco(pg, "line", UI_CX + 24, top, UI_CW - 48, 1)
        UIRow(pg, top, row[1], row[2])
        UIStepper(pg, R, top + UI_ROW // 2, row[3], row[4], row[5], 3600, 64, 0)
        UI.timerPics.Push(P(pg, SG.Add("Text", Format("x{} y{} w{} h{} +0xE", L, top + 74, UI_CW - 48, 44))))
    }
}

BuildKeysPage() {
    pg := "keys"
    R := UI_CX + UI_CW - 24
    t := UICardRows(pg, 92, KEY_ACTIONS.Length, 330)
    for i, a in KEY_ACTIONS {
        cy := t[i] + UI_ROW // 2
        UIRow(pg, t[i], a[2], a[3], 330)
        UIDeco(pg, "key", R - 238, cy - 19, 120, 38)
        SGC["Key_" a[1]] := UITxt(pg, R - 232, cy - 17, 108, 30, "", 11.5, U_TEXT, F_NUM, "Center +0x200")
        UIButton(pg, R - 108, cy - 17, 108, 34, "Change", "link", PanelSetKey.Bind(a[1]), Chr(0xE70F))
    }
    ; (the "Allowed: F keys ..." note no longer fits under 7 rows - KeyAllowed says it when a key is refused)
    UIButton(pg, UI_CX + UI_CW + 8 - 240, 36, 240, 36, "Back to the default keys", "ghost", PanelResetKeys, Chr(0xE777))
}

BuildLanguagePage() {
    pg := "language"
    L := UI_CX + 24, R := UI_CX + UI_CW - 24
    UIButton(pg, UI_CX + UI_CW + 8 - 212, 36, 212, 36, "Show the tour again", "ghost", (*) => Tour(), Chr(0xE897))
    rows := (LANG_LIST.Length + 1) // 2
    UICard(pg, 92, 76 + rows * 38)
    UILabel(pg, L, 106, 400, 24, "Language", 16, U_TEXT)
    UIHelp(pg, L + GpTextW(OVMeasure(), Lng("Language"), 16, F_UI) + 8, 108, Lng("Game words (modifiers, rewards, map and raid names) stay in English, like in the game. Discord messages too."))
    UITxt(pg, L, 132, R - L, 18, Lng("Auto uses the language Windows is set to."), 9, U_MUTE)
    cw := (R - L) // 2
    for i, it in LANG_LIST                                   ; pick one: round radio buttons
        UIChip(pg, L + Mod(i - 1, 2) * cw, 158 + ((i - 1) // 2) * 38, cw - 10, it[1] = "auto" ? Lng(it[2]) : it[2]
            , ((cc) => UI.lang = cc).Bind(it[1]), ((cc, *) => (UI.lang := cc)).Bind(it[1]), 32, false, true)
    y := 92 + 76 + rows * 38 + 12
    t := UICardRows(pg, y, 1)
    UIRow(pg, t[1], "Run as administrator", "Needed for the CPU temperature, and when Roblox runs as admin.", 380, UI_ROW, "Windows asks each time it starts.")
    UIRadio(pg, R, t[1] + UI_ROW // 2, [["Yes", () => UI.admin, (*) => (UI.admin := true)], ["No", () => !UI.admin, (*) => (UI.admin := false)]])
    UINote(pg, UI_CX, t[1] + UI_ROW + 12, UI_CW, 20, A_IsAdmin ? "Right now: running as admin" : "Right now: not running as admin", A_IsAdmin ? C_GOOD : U_MUTE)
    ; a clean copy for friends
    t2 := UICardRows(pg, t[1] + UI_ROW + 44, 1)
    UIRow(pg, t2[1], "Share with friends", "A ready-to-send copy and a zip, with one Start Duck file.", 360, UI_ROW, "Without your Discord webhook and bot token.")
    UI.shareBtn := UIButton(pg, R - 156, t2[1] + UI_ROW // 2 - 18, 156, 36, "Make a copy", "ghost", PanelShare, Chr(0xE72D))
}

; ---- locked files -------------------------------------------------------------
; Share copies hold the recordings and build pictures LOCKED: "Female Raid.txt.lock" is the file
; scrambled with AES (Windows' own BCrypt), so double-clicking it shows nothing useful. Duck
; unlocks it in memory when it needs it - nothing unlocked is ever written to disk. (It stops
; casual copying; the key is in this script, so it isn't proof against someone who reads code.)
HasFile(path) => FileExist(path) || FileExist(path ".lock")
ReadTextFile(path) => FileExist(path) ? FileRead(path) : LTrim(StrGet(DuckUnlock(path ".lock"), "UTF-8"), Chr(0xFEFF))

; recordings (.txt) and build pictures are locked in share copies; everything else is copied as it is
ShareFile(src, dir) {
    SplitPath(src, &name)
    if RegExMatch(name, "i)\.txt$|build|nodivine|colossal|^duck\.png$") {
        DuckLockFile(src, dir "\" name ".lock")
        try FileDelete(dir "\" name)              ; an unlocked copy from an older share
    } else
        FileCopy(src, dir "\" name, true)
}

DuckLockFile(src, dst) {
    raw := FileRead(src, "RAW")
    iv := Buffer(16)
    loop 16
        NumPut("UChar", Random(0, 255), iv, A_Index - 1)
    enc := DuckCrypt(raw, raw.Size, true, iv)
    hdr := Buffer(8, 0)
    StrPut("DUCK1", hdr, "CP0")
    fo := FileOpen(dst, "w", "CP0")              ; raw bytes, no text marker at the start
    fo.RawWrite(hdr, 5)
    fo.RawWrite(iv, 16)
    fo.RawWrite(enc, enc.Size)
    fo.Close()
}

; the unlocked bytes of a .lock file (a Buffer)
DuckUnlock(path) {
    raw := FileRead(path, "RAW")
    if (raw.Size < 37 || StrGet(raw, 5, "CP0") != "DUCK1")
        throw Error(path " isn't a Duck locked file.")
    iv := Buffer(16)
    DllCall("RtlMoveMemory", "Ptr", iv, "Ptr", raw.Ptr + 5, "Ptr", 16)
    return DuckCrypt(raw.Ptr + 21, raw.Size - 21, false, iv)
}

; AES-256-CBC with Windows' BCrypt. data: a Buffer or an address.
DuckCrypt(data, size, encrypt, iv) {
    static key := 0
    if !key {
        key := Buffer(32, 0)
        StrPut("Duck|AOTR farm|Fros|9c41e7b2", key, 32, "UTF-8")
    }
    hAlg := 0, hKey := 0
    if DllCall("bcrypt\BCryptOpenAlgorithmProvider", "Ptr*", &hAlg, "WStr", "AES", "Ptr", 0, "UInt", 0, "UInt")
        throw Error("AES isn't available on this PC.")
    try {
        mode := "ChainingModeCBC"
        DllCall("bcrypt\BCryptSetProperty", "Ptr", hAlg, "WStr", "ChainingMode", "WStr", mode, "UInt", (StrLen(mode) + 1) * 2, "UInt", 0)
        DllCall("bcrypt\BCryptGenerateSymmetricKey", "Ptr", hAlg, "Ptr*", &hKey, "Ptr", 0, "UInt", 0, "Ptr", key, "UInt", 32, "UInt", 0)
        fn := encrypt ? "bcrypt\BCryptEncrypt" : "bcrypt\BCryptDecrypt"
        v := Buffer(16), need := 0
        DllCall("RtlMoveMemory", "Ptr", v, "Ptr", iv, "Ptr", 16)
        DllCall(fn, "Ptr", hKey, "Ptr", data, "UInt", size, "Ptr", 0, "Ptr", v, "UInt", 16, "Ptr", 0, "UInt", 0, "UInt*", &need, "UInt", 1)
        out := Buffer(Max(need, 1)), got := 0
        DllCall("RtlMoveMemory", "Ptr", v, "Ptr", iv, "Ptr", 16)
        r := DllCall(fn, "Ptr", hKey, "Ptr", data, "UInt", size, "Ptr", 0, "Ptr", v, "UInt", 16, "Ptr", out, "UInt", need, "UInt*", &got, "UInt", 1, "UInt")
        if r
            throw Error(Format("Couldn't {} a file (0x{:X}).", encrypt ? "lock" : "unlock", r))
        out.Size := got
        return out
    } finally {
        if hKey
            DllCall("bcrypt\BCryptDestroyKey", "Ptr", hKey)
        DllCall("bcrypt\BCryptCloseAlgorithmProvider", "Ptr", hAlg, "UInt", 0)
    }
}

; ---- a copy to send to friends ------------------------------------------------
; Makes "Duck (share)" next to this folder, and "Duck (share).zip" of it:
;   Start Duck.ahk   - the ONLY file to open
;   How to use.txt
;   Duck files\      - Duck itself, its language / screen files, the recordings and builds (locked),
;                      the duck logo, and a FRESH settings file with only what the recordings need
;                      (fight timing, raid skills, modifiers, extra keys) - nothing personal; max times start at the defaults
; Returns the zip's path, or "" if only the folder could be made.
MakeShareCopy() {
    q := Chr(34), a := Chr(39)
    SplitPath(A_ScriptDir, , &parentDir)
    dest := parentDir "\Duck (share)", inner := dest "\Duck files"
    DirCreate(inner)
    for old in ["AOTR-Farm-V3-Fros.ahk", "AOTR-Farm-V3-Fros.ini"]     ; an older share's V3 files
        try FileDelete(inner "\" old)
    try DirDelete(inner "\debug", true)      ; a log from trying the share copy out: yours, not theirs
    Loop Files inner "\*.lock"                  ; every locked file is made again below - old ones (pictures Duck
        try FileDelete(A_LoopFileFullPath)        ; doesn't use any more) must not stay in the share
    for f in ["AOTR-Farm-V4-Fros.ahk", "AOTR-Lang.ahk", "AOTR-Screens.ahk", "Female Raid.txt", "Female Raid (No Oddball).txt", "Colossal Raid.txt", "Outskirts Mission.txt"
            , "Outskirts Mission (No Divine).txt", "duck.png"
            , "raid-build.png", "raid-build-skills.png", "raid-build-stats.png", "mission-build-game.png", "mission-build-swaps.png"
            , "mission-nodivine-perks.png", "mission-nodivine-skills.png", "mission-nodivine-memories.png", "mission-nodivine-artifacts.png"
            , "raid-colossal-build.png", "raid-colossal-skills.png", "raid-colossal-stats.png", "raid-colossal-crown.png", "raid-colossal-necklace.png"]
        if FileExist(A_ScriptDir "\" f)
            ShareFile(A_ScriptDir "\" f, inner)
    Loop Files A_ScriptDir "\*-build-*-*.png"                ; the build pictures in the other languages
        ShareFile(A_LoopFileFullPath, inner)
    try FileDelete(inner "\duck.ico")                        ; (older shares had it; the icon comes from the locked logo now)
    DirCreate(inner "\tour")                                  ; the quick tour's pictures
    Loop Files A_ScriptDir "\tour\*.jpg" {                    ; locked too
        DuckLockFile(A_LoopFileFullPath, inner "\tour\" A_LoopFileName ".lock")
        try FileDelete(inner "\tour\" A_LoopFileName)         ; an unlocked copy from an older share
    }
    ; the recordings picked right now, if they have other names or live elsewhere
    for rec in [COMBAT_FILE, RAID_FILE] {
        recFull := RecPath(rec)
        SplitPath(recFull, &recName)
        if (FileExist(recFull) && !HasFile(inner "\" recName))
            ShareFile(recFull, inner)
    }
    ; settings: a FRESH file with only what the recordings need to play right. Everything personal
    ; (Discord, bot, VIP code, rejoin, auto stop, keys, mode, language, PC stats ...) is left out, so
    ; it starts at Duck's normal settings on their PC. They get the quick tour and the build questions.
    shareIni := inner "\AOTR-Farm-V4-Fros.ini"
    try FileDelete(shareIni)
    ; (max times are left out: they start at each build's default max time, not yours)
    for key in ["FightStartOffsetMs", "NoDivineFightStartOffsetMs"
              , "OvertimeKeys", "RaidOvertimeKeys", "RaidSkills", "RaidRoundWait", "RaidReplay"
              , "Modifiers", "RaidModifiers", "RaidName", "RaidBuild", "RaidDifficulty"] {
        v := IniRead(INI_FILE, "Settings", key, "")
        if (v != "")
            IniWrite(v, shareIni, "Settings", key)
    }
    others := []
    for , r in RAIDS                                          ; the other raids' own settings (Colossal, No ODDBALL...)
        others.Push(r), r.HasOwnProp("nooddball") ? others.Push(r.nooddball) : 0
    for r in others
        if (r.key != "")
            for key in ["RaidOvertimeKeys", "RaidSkills", "RaidRoundWait", "RaidReplay", "RaidModifiers"] {
                v := IniRead(INI_FILE, "Settings", r.key key, "")
                if (v != "")
                    IniWrite(v, shareIni, "Settings", r.key key)
            }
    IniWrite(0, shareIni, "Settings", "TourDone")           ; they get the quick tour the first time
    SplitPath(RecPath(COMBAT_FILE), &fightName)
    SplitPath(RecPath(RAID_FILE), &raidName)
    IniWrite(fightName, shareIni, "Settings", MISSION_BUILDS[MISSION_BUILD].key "FightFile")   ; (the picked build's key)
    IniWrite(raidName, shareIni, "Settings", RaidSet().key "RaidFile")   ; (the picked raid's key)
    ; the one file to double-click:
    ;   Run('"' A_AhkPath '" "' A_ScriptDir '\Duck files\AOTR-Farm-V4-Fros.ahk"', A_ScriptDir "\Duck files")
    launcher := "#Requires AutoHotkey v2.0`r`n"
        . "; Start Duck - double-click this file. Duck itself is in the " q "Duck files" q " folder.`r`n"
        . "Run(" a q a " A_AhkPath " a q " " q a " A_ScriptDir " a "\Duck files\AOTR-Farm-V4-Fros.ahk" q a
        . ", A_ScriptDir " q "\Duck files" q ")`r`n"
    try FileDelete(dest "\Start Duck.ahk")
    FileAppend(launcher, dest "\Start Duck.ahk", "UTF-8")
    howTo := APP_NAME " - a farming macro for Attack on Titan Revolution (by Fros)`r`n"
        . "Discord said " q "Potential Dangerous Download" q "? Read " q "Is it a virus?" q " at the bottom first.`r`n`r`n"
        . "1. Install AutoHotkey v2 (free): https://www.autohotkey.com  - version 2, not 1.1.`r`n"
        . "2. Double-click  Start Duck  - it's the only file you need to open. The first time it shows a quick tour - read it, it's short.`r`n"
        . "3. Open Attack on Titan Revolution in Roblox and make it fullscreen.`r`n"
        . "   IMPORTANT: set your Roblox language to ENGLISH. In other languages Roblox translates AOTR's menus,`r`n"
        . "   and rejoining, healing, daily rewards and the VIP code won't work (farming and chests still do).`r`n"
        . "4. Press " K("start") " to start farming. " K("pause") " pauses, " K("stop") " stops, "
        . K("panel") " opens the settings, " K("hide") " hides the small box.`r`n`r`n"
        . "Pick Missions or Raids at the top of the Home page (" K("panel") ").`r`n"
        . "Discord updates and Discord control are off - add your own webhook / bot on the Discord pages if you want them.`r`n"
        . "Already use InformaalTask? On the Discord page press  Copy from InformaalTask  - Duck finds InformaalTask by itself`r`n"
        . "(or asks you to pick its Settings.txt). You don't need to move Duck into the InformaalTask folder.`r`n"
        . "You don't need to open anything in the " q "Duck files" q " folder.`r`n`r`n"
        . "Is it allowed? Duck is a macro, not an exploit: it only presses keys, clicks and looks at the screen.`r`n"
        . "Nothing is put inside Roblox and it never reads the game's memory. AOTR staff said macros aren't bannable`r`n"
        . "(i2i / Dani, AOTR senior moderator: " q "macros aren't bannable" q ", " q "if macros were to become bannable we would`r`n"
        . "warn everyone before" q "). AutoHotkey itself isn't a cheat or an exploit - an AOTR game tester (geo) doesn't`r`n"
        . "see AutoHotkey or Python as cheats either. The cursor jumps straight to buttons because Duck already found them in the`r`n"
        . "screen picture - it never reads the game's data. Using a macro to climb the leaderboard can get you taken off the leaderboard.`r`n"
        . "The quick tour shows the staff messages. Rules can change - use Duck at your own risk.`r`n`r`n"
        . "Is it a virus? No.`r`n"
        . "- Discord's " q "Potential Dangerous Download" q " popup shows for every .zip and script file. It's about the file TYPE -`r`n"
        . "  Discord didn't scan Duck or find anything.`r`n"
        . "- There is no .exe in here. Start Duck.ahk and the .ahk files in " q "Duck files" q " are plain text: right-click >`r`n"
        . "  Open with > Notepad and you can read every line. They run through AutoHotkey, which you install yourself.`r`n"
        . "- The .lock files are data, not programs: the fight recordings, build pictures, tour pictures and the logo.`r`n"
        . "  They're scrambled so people can't copy the recordings. They can't run on their own - only Duck reads them.`r`n"
        . "- Duck only goes online to Discord, and only if you add your own webhook or bot.`r`n"
        . "- Some antivirus apps flag AutoHotkey just because it can press keys. That's a known false alarm.`r`n"
    if FileExist(A_ScriptDir "\LICENSE") {                    ; the license goes along, next to Start Duck
        FileCopy(A_ScriptDir "\LICENSE", dest "\LICENSE.txt", true)
        howTo .= "`r`nLicense: the code is CC BY-NC-SA 4.0 - free to use, share and change, but nothing commercial:`r`n"
            . "no selling, paywalls, farming for Robux/money, or monetized videos. Shared changes need a new name,`r`n"
            . "no duck logo, credit to " q "Duck by Fros" q " and this same license. The recordings, pictures and logo`r`n"
            . "are all rights reserved. See LICENSE.txt.`r`n"
    }
    try FileDelete(dest "\How to use.txt")
    FileAppend(howTo, dest "\How to use.txt", "UTF-8")
    ; one file to send
    zip := parentDir "\Duck (share).zip"
    try FileDelete(zip)
    zcmd := "powershell -NoProfile -Command " q "Compress-Archive -Path " a dest "\*" a " -DestinationPath " a zip a " -Force" q
    try RunWait(zcmd, , "Hide")
    LogLine("share copy made: " dest (FileExist(zip) ? " + zip" : " (zip failed)"))
    return FileExist(zip) ? zip : ""
}

PanelShare(*) {
    SetMsg(Lng("Making the copy..."), true, C_AMBER)
    UIBusy(UI.shareBtn, true)
    zip := ""
    try zip := MakeShareCopy()
    catch as err {
        UIBusy(UI.shareBtn, false)
        SetMsg(err.Message, false)
        return
    }
    UIBusy(UI.shareBtn, false)
    SplitPath(A_ScriptDir, , &parentDir)
    if (zip = "") {
        SetMsg(Lng("Made {1} - next to the macro's folder.", "Duck (share)"))
        Run('explorer.exe "' parentDir '\Duck (share)"')
        return
    }
    SetMsg(Lng("Made {1} - next to the macro's folder.", "Duck (share).zip"))
    Run('explorer.exe /select,"' zip '"')
}

; "Farming: Missions (Outskirts)" / "Farming: Raids (Female Titan, Freedom)"
ModeText(mode) => mode = "raid" ? Lng("Farming: {1}", Lng("Raids") " (" StrTitle(RAID_NAME) ", " StrTitle(RAID_DIFF) ")")
                                : Lng("Farming: {1}", Lng("Missions") " (Outskirts)")

; Show the current keys on the Keys page and on the buttons that carry a keycap.
KeyTexts() {
    for a in KEY_ACTIONS
        SGC["Key_" a[1]].Value := K(a[1])
    for hwnd, e in UI.btn
        if (e.HasOwnProp("key") && e.key != "")
            UIPaint(e, UI.hover = hwnd)
}

; "Change": wait for the next key press (Esc = cancel) and use it.
PanelSetKey(act, *) {
    ctl := SGC["Key_" act]
    ctl.Value := "press a key..."
    SetMsg("Press the new key for '" act "' now. Esc = cancel.", true, C_AMBER)
    Suspend(true)                         ; so pressing an old key doesn't start or stop anything
    ih := InputHook("L0 T10")
    ih.KeyOpt("{All}", "E")
    ih.KeyOpt("{LCtrl}{RCtrl}{LAlt}{RAlt}{LShift}{RShift}{LWin}{RWin}", "-E")
    ih.Start()
    ih.Wait()
    Suspend(false)
    if (ih.EndReason != "EndKey" || ih.EndKey = "Escape") {
        ctl.Value := K(act)
        SetMsg("No change.", true, C_MUTED)
        return
    }
    mods := ih.EndMods
    hk := (InStr(mods, "^") ? "^" : "") (InStr(mods, "!") ? "!" : "") (InStr(mods, "+") ? "+" : "") (InStr(mods, "#") ? "#" : "") ih.EndKey
    if !KeyAllowed(hk, act, &why) {
        ctl.Value := K(act)
        SetMsg(why, false)
        return
    }
    KEYS[act] := hk
    SaveSettings()
    RegisterHotkeys()
    KeyTexts()
    UpdateOverlay()
    SetMsg("Saved. " KeyText(hk) " now does: " act ".")
}

PanelResetKeys(*) {
    global KEYS
    KEYS := Map("start", "F8", "pause", "F6", "stop", "F7", "check", "F9", "panel", "F10", "hide", "F5", "quit", "F12")
    SaveSettings()
    RegisterHotkeys()
    KeyTexts()
    UpdateOverlay()
    SetMsg("Keys are back to the defaults")
}

; Keys the game uses (letters, numbers, Space, Shift ...) can't be used alone - the fight
; presses them, so they'd start or stop the macro.
KeyAllowed(hk, act, &why) {
    base := RegExReplace(hk, "^[\^!+#]+")
    mods := SubStr(hk, 1, StrLen(hk) - StrLen(base))
    if (base = "F11") {
        why := "F11 is Roblox's fullscreen key - pick another."
        return false
    }
    if (hk = "!F4" || base ~= "i)^(Escape|LButton|RButton|MButton)$") {
        why := "That key can't be used."
        return false
    }
    free := base ~= "i)^(F([1-9]|1[0-9]|2[0-4])|Insert|Delete|Home|End|PgUp|PgDn|Pause|ScrollLock|AppsKey|Numpad\w+)$"
    if (!free && !InStr(mods, "^") && !InStr(mods, "!")) {
        why := KeyText(hk) " is used in the game. Pick an F key, Insert / Home / End / PgUp / PgDn, a numpad key, or hold Ctrl or Alt with it."
        return false
    }
    for a, kk in KEYS
        if (a != act && kk = hk) {
            why := KeyText(hk) " is already the key for '" a "'."
            return false
        }
    return true
}

; ---- layout building blocks ------------------------------------------------
P(page, ctrl) {
    if (page = "")
        return ctrl
    if !UI.pages.Has(page)
        UI.pages[page] := []
    UI.pages[page].Push(ctrl)
    return ctrl
}

; Something drawn into the page background: "card", "line", "field", "seg", "key" or "label".
UIDeco(pg, kind, x, y, w, h, extra := "") {
    if !UI.deco.Has(pg)
        UI.deco[pg] := []
    d := {t: kind, x: x, y: y, w: w, h: h}
    if IsObject(extra)
        for name, v in extra.OwnProps()
            d.%name% := v
    UI.deco[pg].Push(d)
    return d
}

UICard(pg, y, h) => UIDeco(pg, "card", UI_CX, y, UI_CW, h)

UILabel(pg, x, y, w, h, txt, px, hex, face := F_UI) => UIDeco(pg, "label", x, y, w, h, {txt: Lng(txt), px: px, hex: hex, face: face})

; A card holding n setting rows with thin lines between them. Returns the top of each row.
UICardRows(pg, y, n, descW := 0, rowH := UI_ROW) {
    UICard(pg, y, n * rowH)
    tops := []
    loop n {
        top := y + (A_Index - 1) * rowH
        if (A_Index > 1)
            UIDeco(pg, "line", UI_CX + 24, top, UI_CW - 48, 1)
        tops.Push(top)
    }
    return tops
}

; What colour is behind (x, y) on this page: sidebar, window, card, box or keycap.
UIBgAt(pg, x, y) {
    if (x < UI_SIDE)
        return U_SIDE
    col := U_BASE
    if UI.deco.Has(pg)
        for d in UI.deco[pg]
            if (x >= d.x && x < d.x + d.w && y >= d.y && y < d.y + d.h) {
                switch d.t {
                    case "card": col := U_SURF
                    case "field", "seg": col := U_FIELD
                    case "key": col := U_SURF2
                }
            }
    return col
}

; A text control on whatever colour is behind it.
UITxt(pg, x, y, w, h, txt, size := 10, hex := "", face := "Segoe UI", extra := "") {
    x := Round(x), y := Round(y), w := Round(w), h := Round(h)
    SG.SetFont("norm s" size " c" (hex = "" ? U_TEXT : hex), UIFace(face))
    return P(pg, SG.Add("Text", Format("x{} y{} w{} h{} Background{} {}", x, y, w, h, UIBgAt(pg, x + 1, y + 1), extra), Lng(txt)))
}

; One setting: its name, and ONE clear line under it. The control goes on the right.
; Returns the line so a page can change it later.
; tip: only for rows with more to say than that line (examples, a warning, what 0 / empty means) -
; then a (?) next to the name shows it on hover. Simple rows get no (?).
; (A long translation may wrap to a second line instead of being cut.)
; noSub: the row shows a picture under its name instead - no line control at all, because an
; empty text control lying over the picture paints over it when another window uncovers it.
UIRow(pg, top, title, sub, descW := 380, rowH := UI_ROW, tip := "", noSub := false) {
    L := UI_CX + 24
    ty := top + (rowH < UI_ROW ? 9 : 12)
    UILabel(pg, L, ty, descW + 40, 24, title, 15.5, U_TEXT)
    if (tip != "")
        UIHelp(pg, L + GpTextW(OVMeasure(), Lng(title), 15.5, F_UI) + 8, ty + 2, Lng(tip))
    if noSub
        return ""
    txt := sub = "" ? "" : UIFit(Lng(sub), descW, 2)
    return UITxt(pg, L, top + (rowH < UI_ROW ? 33 : 37), descW, rowH - (rowH < UI_ROW ? 35 : 41), txt, 9, U_MUTE)
}

; txt as it is when it fits in `lines` lines of width w (Segoe UI 9 pt), else cut with "…".
UIFit(txt, w, lines := 1) {
    mc := OVMeasure()
    room := lines > 1 ? w * lines - 40 : w
    if (GpTextW(mc, txt, 12, "Segoe UI") <= room)
        return txt
    out := ""
    for wd in StrSplit(txt, " ") {
        tryOut := out = "" ? wd : out " " wd
        if (GpTextW(mc, tryOut "…", 12, "Segoe UI") > room)
            break
        out := tryOut
    }
    return RTrim(out, " ,;:-(") "…"
}

; The first sentence of txt, cut with "…" if it's still wider than w (Segoe UI 9 pt).
UIShort(txt, w) {
    mc := OVMeasure()
    ; first sentence - but not cut at "e.g." / "ej." or inside brackets
    first := txt, pos := 1
    while (pos := RegExMatch(txt, "[.!?](?=\s|$)", &m, pos)) {
        part := SubStr(txt, 1, pos)
        StrReplace(part, "(", , , &nOpen), StrReplace(part, ")", , , &nClose)
        if (nOpen <= nClose && !RegExMatch(part, "i)(^|[\s(])(\S+\.\S+\.|ej\.|ex\.|hal\.|mis\.|cf\.|etc\.)$")) {
            first := part
            break
        }
        pos += 1
    }
    if (GpTextW(mc, first, 12, "Segoe UI") <= w)
        return first
    out := ""
    for wd in StrSplit(first, " ") {
        tryOut := out = "" ? wd : out " " wd
        if (GpTextW(mc, tryOut "…", 12, "Segoe UI") > w)
            break
        out := tryOut
    }
    if (InStr(out, "(") > InStr(out, ")"))          ; don't leave a bracket open
        out := SubStr(out, 1, InStr(out, "(", , -1) - 1)
    return RTrim(out, " ,;:-(") "…"
}

; A small (?) that shows txt while the mouse is on it.
UIHelp(pg, x, y, txt) => UICtl(pg, x, y, 20, 20, {kind: "help", tip: txt})

; The tabs under a page title (Farm Setup: Missions | Raids | Rejoin | Timers ...), on page pg.
UITabStrip(pg, tabs) {
    x := UI_CX - 8
    for tb in tabs {
        tw := GpTextW(OVMeasure(), Lng(tb[2]), 14.5, F_UI) + 26
        UICtl(pg, x, 58, tw, 32, {kind: "tab", id: tb[1], text: Lng(tb[2]), px: 14.5}, UIShowPage.Bind(tb[1]))
        x += tw + 2
    }
}

; Which sidebar page holds page pg ("farm", "disc" or "" = it's a sidebar page itself)
UIGroupOf(pg) {
    for grp, tabs in UI_TABS
        for tb in tabs
            if (tb[1] = pg)
                return grp
    return ""
}

UIHint(pg, x, y, w, h, text) => UITxt(pg, x, y, w, h, Lng(text), 9, U_MUTE, "Segoe UI", h <= 40 ? "+0x200" : "")

; A box to type in (corners 6). Saves on every change. bad: a function - true = red edge.
UIField(pg, x, y, w, opts, size := 10, face := "Segoe UI Semibold", bad := "") {
    UIDeco(pg, "field", x, y, w, 32, bad ? {bad: bad} : "")
    SG.SetFont("norm s" size " c" U_TEXT, UIFace(face))
    eh := size >= 11 ? 22 : 20
    ed := P(pg, SG.Add("Edit", Format("x{} y{} w{} h{} -E0x200 {} Background{}", x + 10, y + (32 - eh) // 2, w - 20, eh, opts, U_FIELD)))
    ed.OnEvent("Change", UIChanged)
    return ed
}

; A clickable picture. e.kind says how it is drawn (see UIDrawCtl). Clicks go through UIGate, so a
; button that's off (e.off) says why instead of doing something.
UICtl(pg, x, y, w, h, e, fn := "") {
    x := Round(x), y := Round(y), w := Round(w), h := Round(h)
    ctl := P(pg, SG.Add("Text", Format("x{} y{} w{} h{} +0xE +0x100", x, y, w, h)))
    e.ctrl := ctl, e.pg := pg, e.w := w, e.h := h, e.bgc := UIBgAt(pg, x + 1, y + 1)
    UI.btn[ctl.Hwnd] := e
    if fn
        ctl.OnEvent("Click", UIGate.Bind(e, fn))
    UIPaint(e, false)
    return ctl
}

; kind: "ink" (orange, the main action), "ghost" (quiet button), "link" (text with an orange icon),
;       "step" (the − and + next to a number). icon = a Segoe MDL2 Assets character (optional).
; key = an action from KEYS: its key is drawn as a keycap inside the button.
UIButton(pg, x, y, w, h, text, kind, fn, icon := "", key := "") {
    ctl := UICtl(pg, x, y, w, h, {kind: kind, text: Lng(text), icon: icon, key: key}, fn)
    if (kind = "step")
        ctl.OnEvent("DoubleClick", UIGate.Bind(UI.btn[ctl.Hwnd], fn))        ; fast clicking keeps counting
    return ctl
}

UIBtnText(ctl, text, icon := "") {
    text := Lng(text)
    e := UI.btn[ctl.Hwnd]
    if (e.text = text && (icon = "" || e.icon = icon))
        return
    e.text := text
    if (icon != "")
        e.icon := icon
    UIPaint(e, UI.hover = ctl.Hwnd)
}

; A tick box with its label (radio: a round pick-one button).
UIChip(pg, x, y, w, text, isOn, fn, h := 32, locked := false, radio := false) {
    e := {kind: "chip", on: isOn, label: text, locked: locked, radio: radio}
    UICtl(pg, x, y, w, Min(h, 34), e, locked ? "" : UIChipClick.Bind(e, fn))
    UI.chips.Push(e)
    return e.ctrl
}

UIChipClick(e, fn, *) {
    fn()
    UIRepaintChips()
    UIApply()
}

; Yes / No becomes a switch; other choices become a segmented bar.
; items: [[label, isOn, onClick], ...], right-aligned at `right`, centred on `cy`.
UIRadio(pg, right, cy, items, sw := 96) {
    if (items.Length = 2 && items[1][1] = "Yes" && items[2][1] = "No") {
        e := {kind: "toggle", on: items[1][2], onFn: items[1][3], offFn: items[2][3]}
        UICtl(pg, right - 100, cy - 16, 100, 32, e, UIToggleClick.Bind(e))
        UI.chips.Push(e)
        return
    }
    x0 := right - items.Length * sw - 8
    UIDeco(pg, "seg", x0, cy - 20, items.Length * sw + 8, 40)
    for i, it in items {
        e := {kind: "seg", on: it[2], label: Lng(it[1])}
        UICtl(pg, x0 + 4 + (i - 1) * sw, cy - 16, sw, 32, e, UIChipClick.Bind(e, it[3]))
        UI.chips.Push(e)
    }
}

UIToggleClick(e, *) {
    if (e.on)()
        (e.offFn)()
    else
        (e.onFn)()
    UIRepaintChips()
    UIApply()
}

; −  [value]  +   right-aligned at `right`, centred on `cy`.   dec: 0 = whole number, 1 = one decimal,
; -1 = minutes:seconds, -2 = clock time (wraps around midnight)
UIStepper(pg, right, cy, key, step, lo, hi, w := 64, dec := 0) {
    x := right - w - 76
    y := cy - 16
    UIButton(pg, x, y, 32, 32, "−", "step", UIStep.Bind(key, -step, lo, hi, dec))
    SGC[key] := UIField(pg, x + 38, y, w, "Center " (dec = 0 ? "Number" : ""), 11, F_NUM)
    UIButton(pg, x + 44 + w, y, 32, 32, "+", "step", UIStep.Bind(key, step, lo, hi, dec))
}

UIStep(key, d, lo, hi, dec, *) {
    if (dec = -2) {
        cur := ClockMin(SGC[key].Value)
        v := Mod((cur < 0 ? 480 : cur) + d + 1440, 1440)
        txt := Clock12(v)
    } else {
        cur := dec = -1 ? ParseMS(SGC[key].Value, lo) : NumF(SGC[key].Value, lo)
        v := Min(hi, Max(lo, cur + d))
        txt := dec = -1 ? FmtMS(Round(v)) : dec ? Format("{:." dec "f}", v) : Round(v)
    }
    UI.filling := true
    SGC[key].Value := txt
    UI.filling := false
    UIApply()
}

NumF(v, def) {
    v := Trim(StrReplace(v, ",", "."))
    return IsNumber(v) ? v + 0 : def
}

UINav(id, label, icon, y) {
    e := {kind: "nav", id: id, text: label, icon: icon}
    UICtl("", 14, y, UI_SIDE - 28, 38, e, UIShowPage.Bind(id))
    UI.nav[id] := e
}

; ---- drawing ---------------------------------------------------------------
UIPaint(e, hover := false) => UISetPic(e.ctrl, UIDrawCtl(e, hover))

UIRepaintChips() {
    for e in UI.chips
        UIPaint(e, UI.hover = e.ctrl.Hwnd)
}

; ---- drawing ---------------------------------------------------------------
UIDrawCtl(e, hover) {
    c := GpCanvas(e.w, e.h, e.bgc)
    w := e.w, h := e.h
    off := UIOff(e)
    busy := !off && UI.busyBtn = e.ctrl.Hwnd
    hover := hover && !off && !busy
    down := hover && UI.down = e.ctrl.Hwnd
    dy := down ? 1 : 0                                   ; pressed: the label sinks 1 px
    switch e.kind {
        case "ink":                                     ; the ONE solid ember button
            if off
                GpRaised(c, 0, 0, w, h, 6, U_SURF2, U_LINE2, U_HI)
            else {
                f := down ? U_ACCD : hover ? U_ACCH : U_ACC
                GpRaised(c, 0, 0, w, h, 6, f, U_ACCD, down ? f : U_ACCHI)
            }
            UIBtnLabel(c, e, off ? U_DIS : U_INKD, 14, dy)
        case "ghost":
            if off
                GpRaised(c, 0, 0, w, h, 6, U_SURF2, U_LINE2, U_SURF2)
            else {
                f := down ? U_FIELD : hover ? U_HOV : U_SURF2
                GpRaised(c, 0, 0, w, h, 6, f, busy ? C_AMBER : hover ? U_LINE3 : U_LINE2, down ? f : U_HI)
            }
            UIBtnLabel(c, e, off ? U_DIS : busy ? U_BODY : U_TEXT, 13.5, dy, off ? U_DIS : busy ? C_AMBER : hover ? U_TEXT : U_BODY, busy ? Chr(0xE895) : "")
        case "soft":                                    ; a second action: ember tint, never solid
            f := off ? U_SURF2 : down ? U_FIELD : hover ? "33221A" : U_TINT
            GpRaised(c, 0, 0, w, h, 6, f, off ? U_LINE2 : hover ? "6E4526" : U_TINTL, off || down ? f : "5C3A22")
            UIBtnLabel(c, e, off ? U_DIS : hover ? "FFB57A" : U_TINTT, 13.5, dy)
        case "link":
            if hover
                GpRound(c, 0, 0, w, h, 6, down ? U_FIELD : U_HOV)
            UIBtnLabel(c, e, off ? U_DIS : hover ? U_TEXT : U_BODY, 13.5, dy, off ? U_DIS : U_TINTT)
        case "step":
            f := down ? U_FIELD : hover ? U_HOV : U_SURF2
            GpRaised(c, 0, 0, w, h, 6, f, hover ? U_LINE3 : U_LINE2, down ? f : U_HI)
            GpText(c, e.text, 0, dy - 1, w, h, 17, hover ? U_TEXT : U_BODY, "Segoe UI Semibold", 1)
        case "chip":
            on := (e.on)()
            bx := 2, by := (h - 18) / 2
            if e.radio {                                    ; pick one: a ring, filled when picked
                GpDot(c, bx + 9, by + 9, 9, on ? U_TINTT : hover ? U_TINTL : U_LINE3)
                GpDot(c, bx + 9, by + 9, 7.6, down ? U_HOV : on ? U_TINT : U_FIELD)
                if on
                    GpDot(c, bx + 9, by + 9, 4.2, U_TINTT)
                GpText(c, e.label, 30, dy, w - 30, h, 14, on || hover ? U_TEXT : U_BODY, F_BODY, 0)
                return GpDone(c)
            }
            if e.locked {                                   ; always on in FREEDOM: grey tick + a lock after the name
                GpRound(c, bx, by, 18, 18, 4, U_SURF2, U_LINE2)
                GpLines(c, U_MUTE, 2, bx + 4.6, by + 9.4, bx + 7.8, by + 12.6, bx + 13.6, by + 6)
                lw := Min(GpTextW(c, e.label, 14, F_BODY), w - 52)
                GpText(c, e.label, 30, 0, lw + 4, h, 14, U_BODY, F_BODY, 0)
                GpText(c, Chr(0xE72E), 30 + lw + 8, 0, 16, h, 10, U_MUTE, "Segoe MDL2 Assets", 1)
                return GpDone(c)
            }
            if on {                                         ; ticked: soft ember tint, not a solid block
                GpRound(c, bx, by, 18, 18, 4, down ? U_FIELD : U_TINT, hover ? U_TINTT : U_TINTL)
                GpLines(c, U_TINTT, 2, bx + 4.6, by + 9.4, bx + 7.8, by + 12.6, bx + 13.6, by + 6)
            } else
                GpRound(c, bx, by, 18, 18, 4, down ? U_HOV : U_FIELD, hover ? U_TINTL : U_LINE3, 1.2)
            cpx := 14
            while (cpx > 11.5 && GpTextW(c, e.label, cpx, F_BODY) > w - 32)
                cpx -= 0.5
            GpText(c, e.label, 30, dy, w - 30, h, cpx, on || hover ? U_TEXT : U_BODY, F_BODY, 0)
        case "toggle":                                      ; on: ember tint track, ember knob
            on := (e.on)()
            tw := 44, th := 24, tx := w - tw, ty := (h - th) / 2
            if on
                GpRound(c, tx, ty, tw, th, th / 2, down ? U_FIELD : U_TINT, hover ? U_TINTT : U_TINTL)
            else
                GpRound(c, tx, ty, tw, th, th / 2, down ? U_HOV : U_FIELD, hover ? U_LINE3 : U_LINE2)
            GpDot(c, on ? tx + tw - th / 2 : tx + th / 2, ty + th / 2, th / 2 - 4, on ? U_TINTT : hover ? U_BODY : U_MUTE)
            GpText(c, Lng(on ? "On" : "Off"), 0, 0, tx - 10, h, 12.5, on ? U_TEXT : U_MUTE, F_UI, 2)
        case "seg":                                         ; picked: an elevated neutral pill in the recessed track
            on := (e.on)()
            if on
                GpRaised(c, 0, 0, w, h, 6, U_SEGON, U_LINE3, U_HI)
            else if hover
                GpRound(c, 0, 0, w, h, 6, down ? U_FIELD : U_SURF)
            spx := 13.5                                     ; long labels (No ODDBALL, other languages) shrink to fit
            while (spx > 10.5 && GpTextW(c, e.label, spx, F_UI) > w - 10)
                spx -= 0.5
            GpText(c, e.label, 0, dy, w, h, spx, on || hover ? U_TEXT : U_MUTE, F_UI, 1)
        case "tab":                                     ; a tab under a title (or on Home's bottom card)
            sel := e.HasOwnProp("sel") ? (e.sel)() : UI.page = e.id
            if (!sel && hover)
                GpRound(c, 0, 2, w, h - 7, 6, down ? U_FIELD : e.bgc = U_SURF ? U_HOV : U_NAVH)
            GpText(c, e.text, 0, dy - 2, w, h - 4, e.px, sel || hover ? U_TEXT : U_MUTE, F_UI, 1)
            if sel
                GpRound(c, 14, h - 2, w - 28, 2, 1, U_TINTT)
        case "pre":                                     ; a pre-flight card on Home: label, value, OK / fix it
            inf := PreInfo(e.id)
            warn := inf.st = "warn"
            f := down ? U_FIELD : hover ? U_HOV : U_SURF2
            GpRaised(c, 0, 0, w, h, 8, f, warn ? "8C" C_AMBER : hover ? U_LINE3 : U_LINE2, down ? f : U_HI)
            GpText(c, inf.label, 14, 5 + dy, w - 52, 16, 10.5, U_MUTE, "Segoe UI Semibold", 0)
            vpx := 15
            while (vpx > 11.5 && GpTextW(c, inf.value, vpx, F_UI) > w - 52)
                vpx -= 0.5
            GpText(c, inf.value, 14, 20 + dy, w - 52, 22, vpx, warn ? C_AMBER : U_TEXT, F_UI, 0)
            GpText(c, inf.detail, 14, 41 + dy, w - 52, 16, 10.5, warn ? C_AMBER : U_BODY, "Segoe UI", 0)
            if (inf.st != "") {
                sc := warn ? C_AMBER : C_GOOD
                GpDot(c, w - 24, h / 2, 11, warn ? C_AMBERBG : C_GOODBG)
                GpText(c, warn ? Chr(0xE7BA) : Chr(0xE73E), w - 35, 0, 22, h, 10, sc, "Segoe MDL2 Assets", 1)
            } else
                GpText(c, Chr(0xE76C), w - 32, dy, 16, h, 9, hover ? U_TINTT : U_MUTE, "Segoe MDL2 Assets", 1)
        case "guide":                                   ; "First time? Quick guide" - folds open
            if hover
                GpRound(c, 0, 0, w, h, 8, down ? U_FIELD : U_HOV)
            GpText(c, Chr(0xE82F), 12, dy, 22, h, 13, U_TINTT, "Segoe MDL2 Assets", 1)
            GpText(c, Lng("First time? Quick guide"), 42, dy, w - 90, h, 14, U_TEXT, F_UI, 0)
            GpText(c, UI.guide = "open" ? Chr(0xE70E) : Chr(0xE70D), w - 32, dy, 20, h, 10, hover ? U_TEXT : U_MUTE, "Segoe MDL2 Assets", 1)
        case "icon":                                    ; a small icon button (the guide's X)
            if hover
                GpRound(c, 3, 3, w - 6, h - 6, 6, down ? U_FIELD : U_HOV)
            GpText(c, e.icon, 0, dy, w, h, 10, hover ? U_TEXT : U_MUTE, "Segoe MDL2 Assets", 1)
        case "help":                                    ; (?) - its text shows on hover
            GpDot(c, w / 2, h / 2, 8, hover ? U_TINTT : U_LINE3)
            GpDot(c, w / 2, h / 2, 6.8, e.bgc)
            GpText(c, "?", 0, 0, w, h, 10.5, hover ? U_TEXT : U_MUTE, "Segoe UI Semibold", 1)
        case "nav":
            sel := (UI.page = e.id || UIGroupOf(UI.page) = e.id)
            if sel                                          ; the page you're on: a raised pill, ember-tint icon
                GpRound(c, 0, 0, w, h, 7, U_PILL, U_LINE2)
            else if hover
                GpRound(c, 0, 0, w, h, 7, down ? U_FIELD : U_NAVH)
            GpText(c, e.icon, 12, dy, 24, h, 14, sel ? U_TINTT : hover ? U_BODY : U_MUTE, "Segoe MDL2 Assets", 1)
            GpText(c, e.text, 44, dy, w - 50, h, 13.5, sel || hover ? U_TEXT : U_BODY, sel ? F_UI : F_BODY, 0)
    }
    return GpDone(c)
}

; icon + text (+ the key as a keycap), centred together in the button
UIBtnLabel(c, e, hex, px, dy := 0, iconHex := "", icon := "") {
    icon := icon != "" ? icon : e.icon
    iconHex := iconHex != "" ? iconHex : hex
    kt := e.HasOwnProp("key") && e.key != "" ? K(e.key) : ""
    if (icon = "" && kt = "") {
        GpText(c, e.text, 0, dy, e.w, e.h, px, hex, F_UI, 1)
        return
    }
    tw := GpTextW(c, e.text, px, F_UI)
    iw := icon != "" ? px + 2 + 9 : 0
    kw := kt != "" ? GpTextW(c, kt, px - 3, F_NUM) + 14 : 0
    x0 := Max(4, (e.w - (iw + tw + (kw ? 10 + kw : 0))) / 2)
    if (icon != "")
        GpText(c, icon, x0, dy, px + 2, e.h, px - 1, iconHex, "Segoe MDL2 Assets", 1)
    GpText(c, e.text, x0 + iw, dy, Max(Min(tw + 6, e.w - x0 - iw), 10), e.h, px, hex, F_UI, 0)
    if (kt != "") {
        kx := x0 + iw + tw + 10, kh := 20, ky := (e.h - kh) / 2 + dy
        if (e.kind = "ink")
            GpRound(c, kx, ky, kw, kh, 4, hex = U_DIS ? U_FIELD : "30" U_INKD, hex = U_DIS ? U_LINE2 : "")
        else
            GpRound(c, kx, ky, kw, kh, 4, U_FIELD, U_LINE2)
        GpText(c, kt, kx, ky, kw, kh, px - 3, e.kind = "ink" ? hex : hex = U_DIS ? U_DIS : U_BODY, F_NUM, 1)
    }
}

; Background of the whole window for one page: sidebar, brand, cards, boxes, headings.
UIRenderBg(pg) {
    c := GpCanvas(UI_W, UI_H, U_BASE)
    GpRound(c, 0, 0, UI_SIDE, UI_H, 0, U_SIDE)
    GpRound(c, UI_SIDE - 1, 0, 1, UI_H, 0, U_LINE)
    ; brand: the round duck logo, the name, and what it is
    GpLogo(c, 20, 22, 44)
    GpText(c, APP_NAME, 74, 22, UI_SIDE - 82, 26, 20, U_TEXT, F_HEAD, 0)
    GpText(c, APP_TAG, 74, 47, UI_SIDE - 82, 18, 11.5, U_MUTE, "Segoe UI", 0)
    GpRound(c, 24, UI_H - 66, UI_SIDE - 48, 1, 0, U_LINE)
    if UI.deco.Has(pg)
        for d in UI.deco[pg]
            UIDrawDeco(c, d)
    UISetPic(UI.bg, GpDone(c))
}

UIDrawDeco(c, d) {
    switch d.t {
        case "card":  GpRaised(c, d.x, d.y, d.w, d.h, 10, U_SURF, U_LINE2, U_RIM)
        case "line":  GpRound(c, d.x, d.y, d.w, d.h, 0, U_LINE)
        case "field": GpRound(c, d.x, d.y, d.w, d.h, 6, U_FIELD, d.HasOwnProp("bad") && (d.bad)() ? C_BAD : U_LINE2)
        case "seg":   GpRound(c, d.x, d.y, d.w, d.h, 8, U_FIELD, U_LINE)
        case "key":
            GpRound(c, d.x, d.y, d.w, d.h, 5, U_FIELD)
            GpRound(c, d.x, d.y, d.w, d.h - 4, 5, U_SURF2, U_LINE3)
        case "label": GpText(c, d.txt, d.x, d.y, d.w, d.h, d.px, d.hex, d.face, d.HasOwnProp("align") ? d.align : 0)
        case "icon":  GpText(c, d.txt, d.x, d.y, d.w, d.h, 12, d.hex, "Segoe MDL2 Assets", 1)
    }
}

; ---- GDI+ ------------------------------------------------------------------
GpStart() {
    static tok := 0
    if !tok {
        DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
        si := Buffer(24, 0)
        NumPut("UInt", 1, si)
        DllCall("gdiplus\GdiplusStartup", "UPtr*", &tok, "Ptr", si, "Ptr", 0)
    }
}

; "RRGGBB" (alpha 255 or the one given) or "AARRGGBB"
Argb(hex, alpha := 255) => StrLen(hex) = 8 ? Integer("0x" hex) : (alpha << 24) | Integer("0x" hex)

; A canvas of w x h panel units, made at the real pixel size (panel units x DPI scale).
; The round logo (duck.png) at x, y, size s (in layout units). Falls back to a mint dot with
; the first letter if the picture is missing.
GpLogo(c, x, y, s) {
    static img := -1
    if (img = -1)
        img := GpImg(APP_LOGO)          ; (a copy in memory; also reads the locked duck.png of share copies)
    if !img {
        GpRound(c, x, y, s, s, s / 2, U_ACC)
        GpText(c, SubStr(APP_NAME, 1, 1), x, y, s, s, s * 0.42, U_INKD, "Segoe UI Semibold", 1)
        return
    }
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", c.gr, "Int", 7)          ; high quality shrink
    DllCall("gdiplus\GdipDrawImageRect", "Ptr", c.gr, "Ptr", img, "Float", x, "Float", y, "Float", s, "Float", s)
}

; The duck as an icon of size px: from duck.ico, or drawn from the logo (share copies have no duck.ico -
; their duck.png is locked). 0 = no duck to show.
DuckIcon(px) {
    ico := A_ScriptDir "\duck.ico"
    if FileExist(ico)
        return DllCall("LoadImage", "Ptr", 0, "Str", ico, "UInt", 1, "Int", px, "Int", px, "UInt", 0x10, "Ptr")
    logo := GpImg(APP_LOGO)
    if !logo
        return 0
    bmp := 0, gr := 0, hIcon := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", px, "Int", px, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bmp)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &gr)
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", gr, "Int", 7)
    DllCall("gdiplus\GdipDrawImageRectI", "Ptr", gr, "Ptr", logo, "Int", 0, "Int", 0, "Int", px, "Int", px)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gr)
    DllCall("gdiplus\GdipCreateHICONFromBitmap", "Ptr", bmp, "Ptr*", &hIcon)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    return hIcon
}

; duck.ico as a window's title-bar / taskbar icon (small + big sizes for this DPI)
SetDuckIcon(hwnd) {
    static small := 0, big := 0
    if !small {
        small := DuckIcon(DllCall("GetSystemMetrics", "Int", 49))
        big := DuckIcon(DllCall("GetSystemMetrics", "Int", 11))
    }
    if !small
        return
    DllCall("SendMessage", "Ptr", hwnd, "UInt", 0x80, "Ptr", 0, "Ptr", small)    ; WM_SETICON ICON_SMALL
    DllCall("SendMessage", "Ptr", hwnd, "UInt", 0x80, "Ptr", 1, "Ptr", big)      ; ICON_BIG
}

GpCanvas(w, h, bg) {
    GpStart()
    bmp := 0, gr := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", Round(w * UI_S), "Int", Round(h * UI_S), "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bmp)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &gr)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", gr, "Int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", gr, "Int", 4)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", gr, "Int", 4)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", gr, "UInt", Argb(bg))
    DllCall("gdiplus\GdipScaleWorldTransform", "Ptr", gr, "Float", UI_S, "Float", UI_S, "Int", 0)
    return {bmp: bmp, gr: gr}
}

GpDone(c) {
    hbm := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", c.bmp, "Ptr*", &hbm, "UInt", 0xFF000000)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", c.gr)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", c.bmp)
    return hbm
}

; Put a bitmap into a picture control and free the one it had.
UISetPic(ctl, hbm) {
    old := SendMessage(0x172, 0, hbm, ctl)              ; STM_SETIMAGE
    if old
        DllCall("DeleteObject", "Ptr", old)
    if (SendMessage(0x173, 0, 0, ctl) != hbm)           ; the control kept its own copy
        DllCall("DeleteObject", "Ptr", hbm)
}

GpPath(x, y, w, h, rad) {
    pth := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pth)
    if (rad <= 0) {
        DllCall("gdiplus\GdipAddPathRectangle", "Ptr", pth, "Float", x, "Float", y, "Float", w, "Float", h)
        return pth
    }
    dd := Min(rad * 2, w, h)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pth, "Float", x, "Float", y, "Float", dd, "Float", dd, "Float", 180, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pth, "Float", x + w - dd, "Float", y, "Float", dd, "Float", dd, "Float", 270, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pth, "Float", x + w - dd, "Float", y + h - dd, "Float", dd, "Float", dd, "Float", 0, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pth, "Float", x, "Float", y + h - dd, "Float", dd, "Float", dd, "Float", 90, "Float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", pth)
    return pth
}

; Rounded rectangle: fill colour and/or outline colour ("" = none).
GpRound(c, x, y, w, h, rad, fillHex, lineHex := "", lw := 1) {
    if (fillHex != "") {
        pth := GpPath(x, y, w, h, rad)
        br := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", Argb(fillHex), "Ptr*", &br)
        DllCall("gdiplus\GdipFillPath", "Ptr", c.gr, "Ptr", br, "Ptr", pth)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pth)
    }
    if (lineHex != "") {
        hw := lw / 2
        pth := GpPath(x + hw, y + hw, w - lw, h - lw, Max(rad - hw, 0))
        pen := 0
        DllCall("gdiplus\GdipCreatePen1", "UInt", Argb(lineHex), "Float", lw, "Int", 0, "Ptr*", &pen)
        DllCall("gdiplus\GdipDrawPath", "Ptr", c.gr, "Ptr", pen, "Ptr", pth)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pen)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pth)
    }
}

; A raised surface: 1 px edge all round, a 1 px lighter line along the inside of the top edge
; (it follows the corners), then the fill. Reads as a layer lit from above, not a flat slab.
GpRaised(c, x, y, w, h, rad, fillHex, edgeHex, hiHex) {
    d := 1 / UI_S                                       ; one real pixel
    GpRound(c, x, y, w, h, rad, edgeHex)
    GpRound(c, x + d, y + d, w - 2 * d, h - 2 * d, Max(rad - d, 0), hiHex)
    GpRound(c, x + d, y + 2 * d, w - 2 * d, h - 3 * d, Max(rad - d, 0), fillHex)
}

; Status colours: the dot / text colour and its soft pill fill (running, paused, stopped, idle).
StatusTone(col, &fill) {
    if (col = C_GOOD || col = C_AMBER || col = C_BAD) {
        fill := col = C_GOOD ? C_GOODBG : col = C_AMBER ? C_AMBERBG : C_BADBG
        return col
    }
    fill := C_IDLEBG
    return C_IDLE
}

; A compact status pill: soft tinted fill, a coloured dot, the text. Returns its width.
GpStatusPill(c, x, y, h, text, col, px := 11.5, maxW := 0) {
    tone := StatusTone(col, &fill)
    face := F_UI
    tw := GpTextW(c, text, px, face)
    if (maxW && tw + h + 6 > maxW)
        tw := maxW - h - 6
    w := tw + h + 6
    GpRound(c, x, y, w, h, h / 2, fill)
    GpDot(c, x + h / 2 + 1, y + h / 2, 3.2, tone)
    GpText(c, text, x + h - 1, y, tw + 4, h, px, tone, face, 0)
    return w
}

GpDot(c, cx, cy, rad, hex) {
    br := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", Argb(hex), "Ptr*", &br)
    DllCall("gdiplus\GdipFillEllipse", "Ptr", c.gr, "Ptr", br, "Float", cx - rad, "Float", cy - rad, "Float", rad * 2, "Float", rad * 2)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

; A line through points x1, y1, x2, y2, ... with round ends (the tick mark).
GpLines(c, hex, lw, pts*) {
    pen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", Argb(hex), "Float", lw, "Int", 0, "Ptr*", &pen)
    DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pen, "Int", 2)
    DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pen, "Int", 2)
    DllCall("gdiplus\GdipSetPenLineJoin", "Ptr", pen, "Int", 2)
    buf := Buffer(pts.Length * 4)
    for i, v in pts
        NumPut("Float", v, buf, (i - 1) * 4)
    DllCall("gdiplus\GdipDrawLines", "Ptr", c.gr, "Ptr", pen, "Ptr", buf, "Int", pts.Length // 2)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pen)
}

GpFont(face, px) {
    static fonts := Map(), fams := Map()
    key := face "|" px
    if fonts.Has(key)
        return fonts[key]
    if !fams.Has(face) {
        fam := 0
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", face, "Ptr", 0, "Ptr*", &fam)
        style := 0
        if (!fam && face = "Segoe UI Semibold") {           ; older Windows: plain Segoe UI in bold
            DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI", "Ptr", 0, "Ptr*", &fam)
            style := 1
        }
        fams[face] := [fam, style]
    }
    font := 0
    DllCall("gdiplus\GdipCreateFont", "Ptr", fams[face][1], "Float", px, "Int", fams[face][2], "Int", 2, "Ptr*", &font)
    fonts[key] := font
    return font
}

; rtl: right-to-left reading order (Arabic). Then GDI+'s "near" side is the right, so GpText
; passes the opposite align to keep the text in the same spot.
GpFormat(align, rtl := false) {
    static fmts := Map()
    key := align "|" rtl
    if !fmts.Has(key) {
        fmt := 0
        DllCall("gdiplus\GdipCreateStringFormat", "Int", 0x1000 | (rtl ? 1 : 0), "Int", 0, "Ptr*", &fmt)   ; one line, no wrapping
        DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", fmt, "Int", align)
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", fmt, "Int", 1)
        DllCall("gdiplus\GdipSetStringFormatTrimming", "Ptr", fmt, "Int", 3)
        fmts[key] := fmt
    }
    return fmts[key]
}

; align: 0 left, 1 centre, 2 right (always centred top-to-bottom in the box)
; Text with Arabic letters is laid out right-to-left, so numbers and English words inside it come
; out in the right order, but it stays where the align puts it.
GpText(c, txt, x, y, w, h, px, hex, face := "Segoe UI", align := 0) {
    if RegExMatch(txt, "[\x{0600}-\x{06FF}\x{FB50}-\x{FEFF}]")
        return GpTextRtl(c, txt, x, y, w, h, px, hex, GpFace(txt, face), align)
    br := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", Argb(hex), "Ptr*", &br)
    rc := Buffer(16)
    NumPut("Float", x, "Float", y, "Float", w, "Float", h, rc)
    DllCall("gdiplus\GdipDrawString", "Ptr", c.gr, "WStr", txt, "Int", -1, "Ptr", GpFont(face, px), "Ptr", rc, "Ptr", GpFormat(align), "Ptr", br)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

GpTextRtl(c, txt, x, y, w, h, px, hex, face, align) {
    br := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", Argb(hex), "Ptr*", &br)
    rc := Buffer(16)
    NumPut("Float", x, "Float", y, "Float", w, "Float", h, rc)
    flip := align = 0 ? 2 : align = 2 ? 0 : 1
    DllCall("gdiplus\GdipDrawString", "Ptr", c.gr, "WStr", txt, "Int", -1, "Ptr", GpFont(face, px), "Ptr", rc, "Ptr", GpFormat(flip, true), "Ptr", br)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

GpTextW(c, txt, px, face) {
    rc := Buffer(16, 0)
    NumPut("Float", 0, "Float", 0, "Float", 2000, "Float", 200, rc)
    out := Buffer(16, 0)
    DllCall("gdiplus\GdipMeasureString", "Ptr", c.gr, "WStr", txt, "Int", -1, "Ptr", GpFont(GpFace(txt, face), px), "Ptr", rc, "Ptr", GpFormat(0), "Ptr", out, "Ptr", 0, "Ptr", 0)
    return NumGet(out, 8, "Float")
}

; The mono face has no Arabic letters: Arabic text is drawn in Segoe UI instead.
GpFace(txt, face) => (!InStr(face, "Segoe") && RegExMatch(txt, "[\x{0600}-\x{06FF}\x{FB50}-\x{FEFF}]"))
    ? (InStr(face, "Semi") ? "Segoe UI Semibold" : "Segoe UI") : face

; The same for a text control (its font is picked once, when it's made).
UIFace(face) => (!InStr(face, "Segoe") && CurLang() = "ar") ? (InStr(face, "Semi") ? "Segoe UI Semibold" : "Segoe UI") : face

; Cascadia Mono for numbers when it's installed (Windows Terminal brings it), else Consolas.
MonoFace() {
    GpStart()
    for f in ["Cascadia Mono", "Consolas"] {
        fam := 0
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", f, "Ptr", 0, "Ptr*", &fam)
        if fam {
            DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", fam)
            return f
        }
    }
    return "Consolas"
}

; highlight whatever button, tick box or menu item the mouse is over
UIHoverTick() {
    if (!SGWin() || !DllCall("IsWindowVisible", "Ptr", SG.Hwnd)) {
        TipHide("panel")
        return
    }
    if (UI.down && !GetKeyState("LButton", "P"))      ; let go somewhere else
        UIMouseUp()
    MouseGetPos(, , &win, &ctl, 2)
    h := (win = SG.Hwnd && ctl != "" && UI.btn.Has(ctl)) ? ctl : 0
    UITipTick(h)
    if (h = UI.hover)
        return
    old := UI.hover
    UI.hover := h
    if (old && UI.btn.Has(old))
        UIPaint(UI.btn[old], false)
    if h
        UIPaint(UI.btn[h], true)
}

UIShowPage(name, *) {
    if UI_TABS.Has(name)                          ; Farm Setup / Discord: the tab you were on last
        name := UI.lastTab.Get(name, UI_TABS[name][1][1])
    grp := UIGroupOf(name)
    if (grp != "")
        UI.lastTab[grp] := name
    UI.page := name
    TipHide("panel")
    shown := DllCall("IsWindowVisible", "Ptr", SG.Hwnd)          ; (redraw-on would also unhide a hidden window)
    if shown
        DllCall("SendMessage", "Ptr", SG.Hwnd, "UInt", 0xB, "Ptr", 0, "Ptr", 0)    ; WM_SETREDRAW off - no flicker
    for pg, ctrls in UI.pages
        for ctl in ctrls
            ctl.Visible := (pg = name)
    for item in UI_PAGES
        if (item[1] = (grp != "" ? grp : name)) {
            UI.title.Value := Lng(item[2])
            UI.sub.Value := grp != "" ? "" : Lng(item[4])
        }
    UI.sub.Visible := grp = ""                    ; (the tabs sit where the sentence was)
    if (name = "home")
        UIHomeVis()
    UIRenderBg(name)
    for id, e in UI.nav
        UIPaint(e, UI.hover = e.ctrl.Hwnd)
    for hwnd, e in UI.btn
        if (e.kind = "tab" && e.pg = name)
            UIPaint(e, UI.hover = hwnd)
    UIRtlAll()
    if shown {
        DllCall("SendMessage", "Ptr", SG.Hwnd, "UInt", 0xB, "Ptr", 1, "Ptr", 0)
        DllCall("RedrawWindow", "Ptr", SG.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x185)    ; repaint everything now
    }
    UpdatePanel()
}



UIToggleHook(*) {
    UI.hookShown := !UI.hookShown
    UIHookMask()
}

UIHookMask() {
    SendMessage(0xCC, UI.hookShown ? 0 : 0x25CF, 0, SGC["Webhook"])
    SGC["Webhook"].Redraw()
    UIBtnText(UI.hookBtn, UI.hookShown ? "Hide" : "Show")
}

; ---- live values ---------------------------------------------------------
UpdatePanel() {
    if (!SGWin() || !DllCall("IsWindowVisible", "Ptr", SG.Hwnd))
        return
    SetTimer(UIRtlAll, -1)                ; right after this update: fix the reading order of new text
    st := G.running ? (G.paused ? "Paused" : "Running") : "Ready"
    col := FlareCol()
    UIStamp(Lng(st), Lng(IsRaid() ? "Raids" : "Missions"), col)
    UIGateTick()
    if (UI.page != "home")
        return
    UI.btn[UI.mainBtn.Hwnd].key := G.running ? "pause" : "start"
    if !G.running
        UIBtnText(UI.mainBtn, "Start farming", ICO.play)
    else if G.paused
        UIBtnText(UI.mainBtn, "Resume", ICO.play)
    else
        UIBtnText(UI.mainBtn, "Pause", ICO.pause)
    UIHomeVis()
    UIHomeTop()
    UIHomeRun()
    UIPreRepaint()
    UIHomeBox()
}

; ---- tooltips: a small dark card under (or above) what the mouse is on ----------------------
; Used by the (?) marks and some buttons in this window, and by the small box's buttons.
; Clicks go through it, it never takes focus, and the screen checks can't see it.
UITipTick(h) {
    e := h && UI.btn.Has(h) ? UI.btn[h] : ""
    if (!e || !e.HasOwnProp("tip") || e.tip = "") {
        TipHide("panel")
        return
    }
    if (UI.tipFor = h && UI.tipOwner = "panel")
        return
    rc := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", h, "Ptr", rc)
    x1 := NumGet(rc, 0, "Int"), y1 := NumGet(rc, 4, "Int")
    TipShow(e.tip, "", x1, y1, NumGet(rc, 8, "Int") - x1, NumGet(rc, 12, "Int") - y1, "panel")
    UI.tipFor := h
}

TipGui() {
    if !UI.tipGui {
        UI.tipGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x80000 +E0x08000000", APP_NAME " tip")
        UI.tipGui.Show("NoActivate x-4000 y-4000 w10 h10")
        DllCall("SetWindowDisplayAffinity", "Ptr", UI.tipGui.Hwnd, "UInt", 0x11)    ; screen checks never see it
    }
    return UI.tipGui
}

; text (wraps), key = a keycap on the right (or ""), anchor = screen rect it belongs to (real pixels).
TipShow(text, key, ax, ay, aw, ah, owner := "panel", savePath := "") {
    mc := OVMeasure()
    lines := GpWrap(mc, text, 12, "Segoe UI", 300, 6)
    tw := 0
    for ln in lines
        tw := Max(tw, GpTextW(mc, ln, 12, "Segoe UI"))
    kw := key != "" ? GpTextW(mc, key, 10.5, F_NUM) + 14 : 0
    W := Round(tw + 24 + (kw ? kw + 10 : 0)), H := lines.Length * 18 + 14
    c := OVCanvas(Round(W * UI_S), Round(H * UI_S))
    GpRound(c, 0.5, 0.5, W - 1, H - 1, 7, C_BOX, U_LINE3)
    for i, ln in lines
        GpText(c, ln, 12, 7 + (i - 1) * 18, tw + 6, 18, 12, U_TEXT, "Segoe UI", 0)
    if kw {
        kx := W - 12 - kw
        GpRaised(c, kx, 7, kw, 18, 4, U_SURF2, U_LINE3, U_HI)
        GpText(c, key, kx, 7, kw, 18, 10.5, U_TEXT, F_NUM, 1)
    }
    g := TipGui()
    if (savePath != "") {                 ; tests: just the picture
        OVPush(c, savePath, -4000, -4000, g, 0)
        return
    }
    x := Round(ax + aw / 2 - c.w / 2), y := Round(ay + ah + 6)
    x := Max(4, Min(x, A_ScreenWidth - c.w - 4))
    if (y + c.h > A_ScreenHeight - 4)
        y := Round(ay - c.h - 6)
    OVPush(c, "", x, y, g)
    DllCall("ShowWindow", "Ptr", g.Hwnd, "Int", 8)                     ; SW_SHOWNA
    DllCall("SetWindowPos", "Ptr", g.Hwnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x213)
    UI.tipOwner := owner
}

; owner "" = whoever showed it; "panel" / "ov" = only if that one showed it.
TipHide(owner := "") {
    if (!UI.tipGui || UI.tipOwner = "" || (owner != "" && UI.tipOwner != owner))
        return
    UI.tipGui.Hide()
    UI.tipOwner := "", UI.tipFor := 0
}

Rep(ch, n) {
    out := ""
    loop n
        out .= ch
    return out
}

; The sidebar footer: a status pill (Running / Paused / Ready ...) and the mode in muted text.
UIStamp(st, mode, color) {
    sig := st "|" mode "|" color
    if (UI.colors.Get(UI.stamp.Hwnd, "") = sig)
        return
    UI.colors[UI.stamp.Hwnd] := sig
    w := UI_SIDE - 40, h := 24
    c := GpCanvas(w, h, U_SIDE)
    pw := GpStatusPill(c, 0, 1, 22, st, color, 11, w - 40)
    GpText(c, mode, pw + 8, 0, w - pw - 8, h, 11.5, U_MUTE, F_BODY, 0)
    UISetPic(UI.stamp, GpDone(c))
}

; Plain text on the panel that contains Arabic letters gets right-to-left reading order
; (WS_EX_RTLREADING), so "." and numbers land at the right end and mixed Arabic + English reads
; correctly. It keeps its place (left stays left). Other text is left alone. Only touches a
; control when its text switches between Arabic and not, so it's cheap to run every second.
UIRtlAll(*) {
    static seen := Map(), owner := 0
    if !SG
        return
    if (owner != SG.Hwnd)                 ; panel was rebuilt (language change): start over
        seen := Map(), owner := SG.Hwnd
    for hwnd, ctl in SG {
        if (ctl.Type != "Text")
            continue
        want := RegExMatch(ctl.Text, "[\x{0600}-\x{06FF}\x{FB50}-\x{FEFF}]") ? 1 : 0
        if (seen.Get(hwnd, 0) = want)
            continue
        seen[hwnd] := want
        ex := DllCall("GetWindowLongPtr", "Ptr", hwnd, "Int", -20, "Ptr")          ; GWL_EXSTYLE
        DllCall("SetWindowLongPtr", "Ptr", hwnd, "Int", -20, "Ptr", want ? ex | 0x2000 : ex & ~0x2000)
        DllCall("InvalidateRect", "Ptr", hwnd, "Ptr", 0, "Int", 1)
    }
}

UISet(ctrl, value, color := "") {
    if (ctrl.Value != String(value))
        ctrl.Value := value
    if (color != "" && (!UI.colors.Has(ctrl.Hwnd) || UI.colors[ctrl.Hwnd] != color)) {
        UI.colors[ctrl.Hwnd] := color
        ctrl.SetFont("c" color)
    }
}

; the big button: Start -> Pause -> Resume
; Start and Resume close this window, so the game gets the keys right away.
PanelMain(*) {
    if !G.running {
        SG.Hide()
        StartMacro()
        if !RB.gui                         ; (not when it's asking about the build)
            ActivateRoblox()
    } else {
        TogglePause()
        if !G.paused {
            SG.Hide()
            ActivateRoblox()
        }
    }
    UpdatePanel()
}

PanelTest(*) {
    ActivateRoblox()
    SetTimer(ShowDetection, -500)
}

; Save a picture of the panel window (used by --shot).
PanelShot(path, g := "") {
    g := g ? g : SG
    WinGetPos(&wx, &wy, &w, &h, g)
    sdc := DllCall("GetDC", "Ptr", 0, "Ptr")
    mdc := DllCall("CreateCompatibleDC", "Ptr", sdc, "Ptr")
    hbm := DllCall("CreateCompatibleBitmap", "Ptr", sdc, "Int", w, "Int", h, "Ptr")
    DllCall("SelectObject", "Ptr", mdc, "Ptr", hbm)
    DllCall("PrintWindow", "Ptr", g.Hwnd, "Ptr", mdc, "UInt", 2)          ; the whole window, dark title bar
    ; then the inside again, drawn by the controls themselves: the compositor's copy (above) of an
    ; off-screen window on a busy PC sometimes misses the background picture
    pt := Buffer(8, 0)
    DllCall("ClientToScreen", "Ptr", g.Hwnd, "Ptr", pt)
    WinGetClientPos(, , &cw, &ch, g)
    cdc := DllCall("CreateCompatibleDC", "Ptr", sdc, "Ptr")
    cbm := DllCall("CreateCompatibleBitmap", "Ptr", sdc, "Int", cw, "Int", ch, "Ptr")
    DllCall("SelectObject", "Ptr", cdc, "Ptr", cbm)
    DllCall("PrintWindow", "Ptr", g.Hwnd, "Ptr", cdc, "UInt", 1)          ; PW_CLIENTONLY
    DllCall("BitBlt", "Ptr", mdc, "Int", NumGet(pt, 0, "Int") - wx, "Int", NumGet(pt, 4, "Int") - wy, "Int", cw, "Int", ch
        , "Ptr", cdc, "Int", 0, "Int", 0, "UInt", 0xCC0020)
    DllCall("DeleteObject", "Ptr", cbm)
    DllCall("DeleteDC", "Ptr", cdc)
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

; ---- fight file ----------------------------------------------------------
UIFightName() {
    SplitPath(COMBAT_FILE, &name)
    missing := !HasFile(RecPath(COMBAT_FILE))
    SGC["FightName"].Value := Lng("Using: {1}", name) (missing ? "   " Lng("(file missing!)") : "")
    SGC["FightName"].SetFont("c" (missing ? C_BAD : U_MUTE))
    bad := false
    try {
        rd := LoadRaid(RAID_FILE)
        info := "  ·  " (rd.custom ? Lng("plays as recorded") : Lng("{1} rounds", rd.rounds.Length))
    } catch {
        info := HasFile(RecPath(RAID_FILE)) ? "  ·  " Lng("no cutscenes found!") : "   " Lng("(file missing!)")
        bad := true
    }
    SGC["RaidName"].Value := Lng("Using: {1}", RaidName()) info
    SGC["RaidName"].SetFont("c" (bad ? C_BAD : U_MUTE))
}

PickRaid(*) {
    global RAID_FILE
    SG.Opt("+OwnDialogs")
    f := FileSelect(3, A_ScriptDir, "Pick a raid recording (an InformaalTask .txt file)", "Raid recordings (*.txt)")
    if (f = "")
        return
    try {
        rd := LoadRaid(f)
    } catch as err {
        SetMsg("Can't use that raid recording - " err.Message, false)
        return
    }
    RAID_FILE := (SubStr(f, 1, StrLen(A_ScriptDir) + 1) = A_ScriptDir "\") ? SubStr(f, StrLen(A_ScriptDir) + 2) : f
    SaveSettings()
    UIFightName()
    if rd.custom
        SetMsg(Format("Raid picked. It plays as you recorded it, from {} s to {} s (Duck still skips cutscenes and opens the chests).", Round(rd.start / 1000), Round(rd.ev[rd.ev.Length].t / 1000)))
    else
        SetMsg(Format("Raid picked. {} rounds found, {} seconds long.", rd.rounds.Length, Round(rd.ev[rd.ev.Length].t / 1000)))
}

PickFight(*) {
    global COMBAT_FILE
    SG.Opt("+OwnDialogs")
    f := FileSelect(3, A_ScriptDir, "Pick a fight recording (an InformaalTask .txt file)", "Fight recordings (*.txt)")
    if (f = "")
        return
    try {
        ev := LoadRecording(f)
    } catch as err {
        SetMsg("That file isn't a fight recording - " err.Message, false)
        return
    }
    ; files in this folder are saved by name only, so the folder can be moved
    COMBAT_FILE := (SubStr(f, 1, StrLen(A_ScriptDir) + 1) = A_ScriptDir "\") ? SubStr(f, StrLen(A_ScriptDir) + 2) : f
    SaveSettings()
    UIFightName()
    msg := Format("Fight picked. {} moves, {} seconds long. Check 'Fight timing' below.", ev.Length, Round(ev[ev.Length].t / 1000))
    SetMsg(msg)
    if !UI.fightRow                       ; the Fight timing row shows up now
        SetTimer(() => (UIRebuild(), SetMsg(msg)), -20)
}

; "Original" buttons: back to the recording Duck came with (for missions: the picked build's own).
; The max time stays as it is; Fight timing goes back to the build's own (and its row goes away).
UseOriginalFight(*) {
    global COMBAT_FILE, COMBAT_ANCHOR_MS
    COMBAT_FILE := MISSION_BUILDS[MISSION_BUILD].file
    COMBAT_ANCHOR_MS := MISSION_BUILDS[MISSION_BUILD].anchor
    SaveSettings()
    UIFightName()
    SetMsg("Back to the original recording")
    if UI.fightRow
        SetTimer(() => (UIRebuild(), SetMsg("Back to the original recording")), -20)
}

UseOriginalRaid(*) {
    global RAID_FILE
    RAID_FILE := RAID_FILE_DEFAULT
    SaveSettings()
    UIFightName()
    SetMsg("Back to the original recording")
}

; ---- load / save (automatic) ---------------------------------------------
FillSettings() {
    UI.filling := true
    UI.rjOn := REJOIN_EVERY > 0                 ; the switch; the number stays put while it is off
    SGC["RejoinEvery"].Value := REJOIN_EVERY > 0 ? REJOIN_EVERY : REJOIN_LAST
    SGC["Vip"].Value := VIP_CODE
    SGC["Webhook"].Value := WEBHOOK
    SGC["WebhookEvery"].Value := WEBHOOK_EVERY
    if SGC.Has("Anchor")
        SGC["Anchor"].Value := Format("{:.1f}", COMBAT_ANCHOR_MS / 1000)
    SGC["Overtime"].Value := OVERTIME_KEYS
    SGC["LoadT"].Value := LOAD_TIMEOUT_MS // 1000
    SGC["MissionT"].Value := FmtMS(MISSION_TIMEOUT_MS // 1000)
    SGC["RaidT"].Value := FmtMS(RAID_TIMEOUT_MS // 1000)
    SGC["RaidOvertime"].Value := RAID_OVERTIME_KEYS
    SGC["ChestTries"].Value := CHEST_TRIES
    UI.mode := GAME_MODE
    UI.mbuild := MISSION_BUILD
    UI.lang := LANG
    UI.pic := WEBHOOK_PICTURE
    UI.pcs := PC_STATS
    SGC["HotC"].Value := HOT_C
    SGC["RejoinT"].Value := REJOIN_TIMEOUT_MS // 1000
    SGC["StuckT"].Value := STUCK_MS // 1000
    UI.raid := RAID_NAME
    UI.rbuild := RAID_BUILD
    for chips, mode in Map(UI.mods, "mission", UI.rmods, "raid") {
        wanted := ModList(mode)
        keys := []
        for name in chips
            keys.Push(name)
        for name in keys
            chips[name] := HasVal(wanted, name)
    }
    UIRepaintChips()
    UIFightName()
    UI.hookShown := false
    UIHookMask()
    SGC["BotToken"].Value := BOT_TOKEN
    SGC["BotChannel"].Value := BOT_CHANNEL
    UI.botOn := BOT_ON
    UI.admin := RUN_ADMIN
    UI.botShown := false
    UIBotMask()
    KeyTexts()
    UIDiscordState()
    UIGateTick()
    UISettingPics()
    UI.filling := false
    SetMsg(Lng("Changes save by themselves."), true, C_MUTED)
}

; The status line at the bottom: green = done / saved, red = a problem, C_AMBER = busy, C_MUTED = nothing to say.
SetMsg(text, ok := true, color := "") {
    text := Lng(text)
    col := color != "" ? color : ok ? C_GOOD : C_BAD
    SGC["Msg"].SetFont("c" col)
    SGC["Msg"].Value := text
    UIDotPic(UI.msgBar, col, U_BASE)
    try DllCall("UpdateWindow", "Ptr", SGC["Msg"].Hwnd)
}

UIChanged(*) {
    UIGateTick()
    if UI.filling
        return
    UIApply()
}

; Read every control, apply it right away and save it.
UIApply() {
    global
    local url, name, n, badLink, m, newLang, newAdmin
    url := Trim(SGC["Webhook"].Value)
    badLink := (url != "" && !RegExMatch(url, "i)^https://(ptb\.|canary\.)?discord(app)?\.com/api/webhooks/"))
    if !badLink
        WEBHOOK := url
    if (badLink != UI.hookBad) {         ; red edge on the link box while the link looks wrong
        UI.hookBad := badLink
        try UIRenderBg(UI.page)
    }
    UIDiscordState()
    MOD_TARGETS        := ModsFrom(UI.mods, MOD_TARGETS)
    RAID_MOD_TARGETS   := ModsFrom(UI.rmods, RAID_MOD_TARGETS)
    RAID_MOD_TARGETS   := RaidModsFixed(RAID_MOD_TARGETS)
    n := Max(1, Num(SGC["RejoinEvery"].Value, REJOIN_LAST))
    if (!UI.rjOn && n != REJOIN_LAST) {        ; changed the number while it was off: that turns it on
        UI.rjOn := true
        UIRepaintChips()
    }
    REJOIN_LAST        := n
    REJOIN_EVERY       := UI.rjOn ? n : 0
    VIP_CODE           := VipClean(SGC["Vip"].Value)
    WEBHOOK_EVERY      := Max(0, Num(SGC["WebhookEvery"].Value, WEBHOOK_EVERY))
    if SGC.Has("Anchor")
        COMBAT_ANCHOR_MS := Round(Max(0, NumF(SGC["Anchor"].Value, COMBAT_ANCHOR_MS / 1000)) * 1000)
    OVERTIME_KEYS      := Trim(SGC["Overtime"].Value)
    RAID_OVERTIME_KEYS := Trim(SGC["RaidOvertime"].Value)
    LOAD_TIMEOUT_MS    := Max(10, Num(SGC["LoadT"].Value, LOAD_TIMEOUT_MS // 1000)) * 1000
    MISSION_TIMEOUT_MS := Max(30, ParseMS(SGC["MissionT"].Value, MISSION_TIMEOUT_MS // 1000)) * 1000
    RAID_TIMEOUT_MS    := Max(30, ParseMS(SGC["RaidT"].Value, RAID_TIMEOUT_MS // 1000)) * 1000
    CHEST_TRIES        := Min(10, Max(1, Num(SGC["ChestTries"].Value, CHEST_TRIES)))
    if (UI.mbuild != MISSION_BUILD && MISSION_BUILDS.Has(UI.mbuild)) {
        SaveSettings()                         ; the old build keeps what its rows said
        MISSION_BUILD := UI.mbuild
        LoadMissionBuild()                     ; the new build's recording, timing and max time
        if SGC.Has("Anchor")
            SGC["Anchor"].Value := Format("{:.1f}", COMBAT_ANCHOR_MS / 1000)
        SGC["MissionT"].Value := FmtMS(MISSION_TIMEOUT_MS // 1000)
        UIFightName()
        if (UI.fightRow != (COMBAT_FILE != MISSION_BUILDS[MISSION_BUILD].file))
            SetTimer(UIRebuild, -20)             ; this build's recording is / isn't your own: Fight timing row
        SetTimer(BuildAsk.Bind("mission"), -60)  ; show the build you just picked
    }
    GAME_MODE          := UI.mode = "raid" ? "raid" : "mission"
    WEBHOOK_PICTURE    := UI.pic
    PC_STATS           := UI.pcs
    HOT_C              := Min(110, Max(0, Num(SGC["HotC"].Value, HOT_C)))
    REJOIN_TIMEOUT_MS  := Max(30, Num(SGC["RejoinT"].Value, REJOIN_TIMEOUT_MS // 1000)) * 1000
    STUCK_MS           := Max(20, Num(SGC["StuckT"].Value, STUCK_MS // 1000)) * 1000
    try UISettingPics()
    if (UI.raid != RAID_NAME && RAIDS.Has(UI.raid))
        SetRaid(UI.raid)                       ; the old raid keeps what its rows said; the window is drawn again
    else if (UI.HasOwnProp("rbuild") && UI.rbuild != RAID_BUILD)
        SetRaidBuild(UI.rbuild)                ; Female: With / No ODDBALL
    newLang           := UI.lang != LANG
    LANG               := UI.lang
    BOT_TOKEN         := RegExReplace(Trim(SGC["BotToken"].Value), "i)^Bot\s+")
    BOT_CHANNEL        := RegExReplace(SGC["BotChannel"].Value, "\D")
    BOT_ON             := UI.botOn
    newAdmin           := UI.admin && !RUN_ADMIN
    RUN_ADMIN          := UI.admin
    if G.running
        G.stopTick := StopTick()
    SaveSettings()
    BotTick()
    if (newAdmin && !A_IsAdmin)
        SetTimer(AskAdmin, -50)
    if newLang {
        SetTimer(UIRebuild, -30)          ; redraw the whole window in the new language
        return
    }
    if badLink
        SetMsg(Lng("That Discord link doesn't look right yet - it starts with https://discord.com/api/webhooks/"), false)
    else if (G.running && GAME_MODE != G.mode)
        SetMsg(Lng("Saved. It switches to {1} the next time you press Start.", Lng(GAME_MODE = "raid" ? "Raids" : "Missions")))
    else                                       ; (no "Saved" after every click - the line just says it)
        SetMsg(Lng("Changes save by themselves."), true, C_MUTED)
    UpdateOverlay()
}

; The modifiers ticked in a chip Map, as "A, B, C" (keeps saved ones that have no chip).
ModsFrom(chips, old) {
    out := ""
    for name in StrSplit(old, ",", " `t") {
        name := StrUpper(name)
        if (name != "" && (!chips.Has(name) || chips[name]))
            out .= (out = "" ? "" : ", ") name
    }
    for name, on in chips
        if (on && !InStr(", " out ", ", ", " name ", "))
            out .= (out = "" ? "" : ", ") name
    return out
}

; The panel window's handle, or 0 when there is none (not built yet, or destroyed by a rebuild).
SGWin() {
    try return SG ? SG.Hwnd : 0
    return 0
}

; Build the window again (after the language changed) and show the same page.
UIRebuild() {
    global SG
    Critical                       ; no timer may run while the window is half gone / half built
    pg := UI.page
    shown := SGWin() && DllCall("IsWindowVisible", "Ptr", SG.Hwnd)
    SetTimer(UIHoverTick, 0)
    old := SG, SG := ""            ; forget it first, then destroy it
    try old.Destroy()
    SGC.Clear()
    for m in [UI.pages, UI.nav, UI.btn, UI.mods, UI.rmods, UI.colors, UI.deco]
        m.Clear()
    UI.chips := [], UI.hover := 0, UI.gated := [], UI.down := 0, UI.busyBtn := 0
    OVS.key := ""
    UpdateOverlay()
    if shown {
        ShowSettings()
        UIShowPage(pg = "" ? "home" : pg)
    }
}

; Copy the Discord link from InformaalTask (Webhook= in its Settings.txt). Duck doesn't have to be
; inside InformaalTask's folder: it looks for InformaalTask by itself (InformaalDirs), and if it can't
; find one with a link, it asks you to pick InformaalTask's Settings.txt.
UseInformaalWebhook(*) {
    SetMsg("Looking for InformaalTask...", true, C_AMBER)
    dirs := InformaalDirs()
    url := ""
    for d in dirs
        if ((url := InformaalHook(d)) != "")
            break
    if (url = "") {
        SetMsg("Pick InformaalTask's Settings.txt (it's in your InformaalTask folder).", true, C_AMBER)
        start := dirs.Length ? dirs[1] : EnvGet("USERPROFILE") "\Downloads"
        f := FileSelect(3, start, APP_NAME "  ·  " Lng("Pick InformaalTask's Settings.txt (it's in your InformaalTask folder)."), "InformaalTask (Settings.txt; InformaalTask*.ahk; InformaalTask*.exe)")
        if (f = "") {
            SetMsg(dirs.Length ? "Found InformaalTask, but it has no Discord link. Add it there first, or paste it here."
                : "Nothing picked. You can also paste your Discord link in the box.", false)
            return
        }
        SplitPath(f, , &d)
        url := InformaalHook(d)
        if (url = "") {
            SetMsg("Couldn't find a Discord link in InformaalTask's settings.", false)
            return
        }
    }
    SGC["Webhook"].Value := url
    UIApply()
    SetMsg("Copied. Now press 'Send a test message'.")
}

; The Discord link in InformaalTask's Settings.txt in folder d ("" = none).
InformaalHook(d) {
    url := ""
    try Loop Read d "\Settings.txt" {
        if RegExMatch(A_LoopReadLine, "i)^\s*Webhook\s*=\s*(https://\S+)", &m)
            url := m[1]
    }
    return url
}

; Folders that look like InformaalTask's (Settings.txt + an InformaalTask file), best first:
; where a running InformaalTask is, the folders Duck is in (3 up), then Downloads / Desktop /
; Documents and the folders in them (2 deep).
InformaalDirs() {
    out := [], seen := Map()
    InfAdd(d) {
        d := RTrim(d, "\")
        if (d = "" || seen.Has(StrLower(d)))
            return
        seen[StrLower(d)] := 1
        if (FileExist(d "\Settings.txt") && FileExist(d "\InformaalTask*"))
            out.Push(d)
    }
    try {
        for pr in ComObjGet("winmgmts:").ExecQuery("SELECT CommandLine FROM Win32_Process WHERE CommandLine LIKE '%Informaal%'")
            for part in StrSplit(pr.CommandLine, Chr(34))
                if RegExMatch(Trim(part), "i)^([a-z]:\\.*)\\[^\\]*Informaal[^\\]*\.(ahk|exe)$", &m)
                    InfAdd(m[1])
    }
    up := A_ScriptDir
    loop 4 {
        InfAdd(up)
        SplitPath(up, , &up)
    }
    home := EnvGet("USERPROFILE")
    for base in [home "\Downloads", A_Desktop, A_MyDocuments, home "\Desktop", home "\Documents", home "\OneDrive\Desktop", home "\OneDrive\Documents"] {
        if !DirExist(base)
            continue
        InfAdd(base)
        Loop Files base "\*", "D" {
            InfAdd(A_LoopFileFullPath)
            Loop Files A_LoopFileFullPath "\*", "D"
                InfAdd(A_LoopFileFullPath)
        }
    }
    return out
}

TestPing(*) {
    url := Trim(SGC["Webhook"].Value)
    if (url = "") {
        SetMsg("Paste your Discord link first.", false)
        return
    }
    SetMsg("Sending...", true, C_AMBER)
    UIBusy(UI.testBtn, true)
    img := UI.pic ? SaveShot("test") : ""
    st := SendWebhook(url, "", img, DiscordCard("test", "It works! Messages will look like this." (img != "" ? " Here's a picture of your screen." : ""), img != "", true))
    UIBusy(UI.testBtn, false)
    if (st >= 200 && st < 300)
        SetMsg("Message sent. Check your Discord" (img != "" ? " - it has a picture." : "."))
    else
        SetMsg("Didn't work (" (st ? "error " st : "no internet?") "). Check the link.", false)
}

; ---- What updates show: a tick list on the left, a picture of the Discord message on the right ----
DShow(k) => k = "pc" ? PC_STATS : k = "picture" ? WEBHOOK_PICTURE : !InStr("," DISCORD_HIDE ",", "," k ",")

DiscordLook(shot := false, *) {
    static hooked := false
    BuildAskClose()
    W := 1000, H := 690, L := 24
    g := Gui("+AlwaysOnTop -MaximizeBox -MinimizeBox", APP_NAME "  ·  " Lng("What updates show"))
    SetDuckIcon(g.Hwnd)
    g.BackColor := U_BASE
    g.MarginX := 0, g.MarginY := 0
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 35, "Int*", 0x0E0E0F, "Int", 4)
    g.OnEvent("Close", BuildAskClose)
    g.OnEvent("Escape", BuildAskClose)
    RB.gui := g, RB.mode := "discord", RB.key := "", RB.btn := Map(), RB.hover := 0, RB.down := 0, RB.onYes := ""
    if !hooked {
        hooked := true
        OnMessage(0x201, RBMouseDown), OnMessage(0x203, RBMouseDown), OnMessage(0x202, RBMouseUp)
    }
    LW := 320, py := 118, rowH := 29
    px := L + LW + 24, pw := W - px - L, ph := H - py - 84
    c := GpCanvas(W, H, U_BASE)
    GpLogo(c, L, 20, 30)
    GpText(c, Lng("Discord"), L + 40, 20, 400, 30, 13, U_MUTE, UIFace(F_UI), 0)
    GpText(c, Lng("What your Discord updates show"), L, 58, W - 2 * L, 34, 22, U_TEXT, UIFace(F_HEAD), 0)
    GpText(c, Lng("Untick what you don't want. The preview changes as you click."), L, 90, LW + 20, 22, 11, U_BODY, "Segoe UI", 0)
    GpText(c, Lng("Preview  ·  sample numbers"), px, 90, pw, 22, 11, U_MUTE, "Segoe UI", 0)
    GpRound(c, px - 1, py - 1, pw + 2, ph + 2, 8, "313338", U_LINE2)
    GpRound(c, L, H - 72, W - 2 * L, 1, 0, U_LINE)
    GpText(c, Lng("PC stats: the CPU temperature needs admin, or HWiNFO with Shared Memory on."), L, H - 38, LW + 120, 20, 9.5, U_MUTE, "Segoe UI", 0)
    bg := g.Add("Text", Format("x0 y0 w{} h{} +0xE +0x4000000", W, H))
    UISetPic(bg, GpDone(c))
    for i, part in D_PARTS
        RBCtl(g, L - 6, py + (i - 1) * rowH, LW, rowH - 2, {kind: "dpart", k: part[1], text: Lng(part[2])}, DPartToggle.Bind(part[1]))
    RB.dprev := g.Add("Text", Format("x{} y{} w{} h{} +0xE", px, py, pw, ph))
    RB.dpw := pw, RB.dph := ph
    UISetPic(RB.dprev, DiscordPreview(pw, ph))
    g.SetFont("s9 c" U_MUTE, "Segoe UI")
    RB.note := g.Add("Text", Format("x{} y{} w{} h20 Background{}", L, H - 60, LW + 120, U_BASE), "")
    RBCtl(g, W - L - 160, H - 60, 160, 40, {kind: "ink", text: Lng("Done"), icon: Chr(0xE73E)}, BuildAskClose)
    RBCtl(g, W - L - 160 - 10 - 230, H - 60, 230, 40, {kind: "ghost", text: Lng("Send a test message"), icon: Chr(0xE724)}, DLookTest)
    if shot {
        g.Show("x-4000 y100 w" W " h" H " NoActivate")
        return
    }
    g.Show("w" W " h" H)
    SetTimer(RBHoverTick, 120)
}

; one part on the list: a tick box and its name (unticked = grey)
RBDrawPart(e, hover) {
    on := DShow(e.k)
    c := GpCanvas(e.w, e.h, U_BASE)
    if hover
        GpRound(c, 0, 0, e.w, e.h, 6, U_SURF)
    by := (e.h - 18) / 2
    GpRound(c, 8, by, 18, 18, 5, on ? C_GOOD : U_BASE, on ? C_GOOD : hover ? U_ACC : U_LINE3, 1.5)
    if on
        GpText(c, Chr(0xE73E), 8, by, 18, 18, 10, "0E1311", "Segoe MDL2 Assets", 1)
    GpText(c, e.text, 38, 0, e.w - 44, e.h, 12.5, on ? U_TEXT : U_MUTE, UIFace(F_UI), 0)
    return GpDone(c)
}

DPartToggle(k, *) {
    global DISCORD_HIDE, PC_STATS, WEBHOOK_PICTURE
    if (k = "pc")
        PC_STATS := !PC_STATS, UI.pcs := PC_STATS
    else if (k = "picture")
        WEBHOOK_PICTURE := !WEBHOOK_PICTURE, UI.pic := WEBHOOK_PICTURE
    else {
        show := !DShow(k), out := ""
        for x in StrSplit(DISCORD_HIDE, ",", " ")
            if (x != "" && x != k)
                out .= (out = "" ? "" : ",") x
        if !show
            out .= (out = "" ? "" : ",") k
        DISCORD_HIDE := out
    }
    SaveSettings()
    try UIRepaintChips()                  ; the panel's own "Add a picture" switch
    for hwnd, e in RB.btn
        if (e.kind = "dpart" && e.k = k)
            RBPaint(e, RB.hover = hwnd)
    UISetPic(RB.dprev, DiscordPreview(RB.dpw, RB.dph))
}

DLookTest(*) {
    if (WEBHOOK = "") {
        RB.note.Opt("c" C_AMBER)
        RB.note.Value := Lng("Paste your Discord link on the Discord page first.")
        return
    }
    RB.note.Opt("c" U_MUTE), RB.note.Value := Lng("Sending...")
    st := SendWebhook(WEBHOOK, "", "", DiscordCard("test", "Test - this is what your updates will show (no picture in tests).", false, true))
    ok := st >= 200 && st < 300
    RB.note.Opt("c" (ok ? C_GOOD : C_BAD))
    RB.note.Value := ok ? Lng("Message sent. Check your Discord.") : Lng("Didn't work - check the link on the Discord page.")
}

; A picture of an update in Discord with the parts ticked right now (sample numbers), fitted in w x h.
DiscordPreview(w, h) {
    NW := 540
    endY := DPLay(OVMeasure(), false, NW)
    full := endY + 14
    big := GpCanvas(NW, full, "313338")
    DPLay(big, true, NW, endY)
    c := GpCanvas(w, h, "313338")
    s := Min(w / NW, h / full)
    dw := NW * s, dh := full * s
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", c.gr, "Int", 7)
    DllCall("gdiplus\GdipDrawImageRectRect", "Ptr", c.gr, "Ptr", big.bmp
        , "Float", (w - dw) / 2, "Float", 0, "Float", dw, "Float", dh
        , "Float", 0, "Float", 0, "Float", NW * UI_S, "Float", full * UI_S, "Int", 2, "Ptr", 0, "Ptr", 0, "Ptr", 0)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", big.gr)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", big.bmp)
    return GpDone(c)
}

; Lays out (draw = false: only measures) the message. Returns where the embed's text ends.
DPLay(c, draw, NW, endY := 0) {
    T := "F2F3F5", B := "DBDEE1", MU := "949BA4", ex := 58, ew := NW - ex - 14
    pad := 12, x := ex + 4 + pad, iw := ew - 4 - 2 * pad
    if draw {
        GpLogo(c, 12, 10, 36)
        GpText(c, APP_NAME, 58, 6, 120, 20, 12.5, T, "Segoe UI Semibold", 0)
        nw := GpTextW(c, APP_NAME, 12.5, "Segoe UI Semibold")
        GpRound(c, 58 + nw + 6, 9, 30, 15, 3, "5865F2")
        GpText(c, "APP", 58 + nw + 6, 9, 30, 15, 8, "FFFFFF", "Segoe UI Semibold", 1)
        GpText(c, "11:25 am", 58 + nw + 42, 6, 100, 20, 9.5, MU, "Segoe UI", 0)
        GpRound(c, ex, 32, ew, endY - 32 + 10, 4, "2B2D31")
        GpRound(c, ex, 32, 4, endY - 32 + 10, 2, "5ED3B3")
    }
    y := 32 + 10
    if draw
        GpText(c, "Farm update", x, y, iw, 18, 12, T, "Segoe UI Semibold", 0)
    y += 24
    if DShow("times") {
        for ln in [["Time:", " Thursday, 3 December 2026 11:25 am"], ["Started:", " Thursday, 3 December 2026 3:24 am"]] {
            if draw {
                lw := GpTextW(c, ln[1], 10.5, "Segoe UI Semibold")
                GpText(c, ln[1], x, y, 80, 16, 10.5, B, "Segoe UI Semibold", 0)
                GpText(c, ln[2], x + lw - 2, y, iw - lw, 16, 10.5, B, "Segoe UI", 0)
            }
            y += 16
        }
        y += 8
    }
    ; the fields, the same way Discord puts them: up to 3 side by side, others full width
    mods := ""
    for m in ModList(IsRaid() ? "raid" : "mission")
        mods .= (mods = "" ? "" : ", ") StrTitle(m)
    ri := RecInfo()
    f := []
    add := (k, x*) => DShow(k) ? f.Push(x) : 0
    add("farming", "Farming", IsRaid() ? "Raids · " RaidTitle() " · " StrTitle(RAID_DIFF) : "Missions · Outskirts · " MissionBuildName(), true)
    add("recording", "Recording", (ri.custom ? "Custom" : "Original") " · " ri.name, true)
    add("modifiers", "Modifiers", mods = "" ? "none" : mods, true)
    add("games", "Games", "184 (184 won, 0 lost) · 100%", true)
    add("runtime", "Run time", "8:01:00", true)
    add("perhour", "Games / hour", "23.0", true)
    add("macrotimer", "Macro timer", "02:03", true)
    add("average", "Average / fastest", "01:58 / 01:41", true)
    add("completed", IsRaid() ? "Raid completed" : "Mission completed", "01:30", true)
    add("rejoins", "Rejoins", "4 (off)", true)
    add("server", "Server", "VIP", true)
    if PC_STATS
        f.Push(["PC", "CPU        15%`nGPU        16%   57°C   VRAM 2.3/6.0 GB`nMemory     12.5 / 15.8 GB (79%)", false, "code"])
    if DShow("rewards") {
        if IsRaid() {
            f.Push(["Rewards since Start", "Gold 67,419,750", false])
            f.Push(["Perks", "Epic 216`nLegendary 129`nMythical 17", true])
            f.Push(["Vessels", "Blossoms 3`nVoid's Call 2`nPugilist 1", true])
            f.Push(["Fragments", "Body 5`nDefense 4`nOffense 7", true])
            f.Push(["Cosmetics", "Fractured Surge 91`nAttire 85`nPonchos 63", true])
            f.Push(["Artifacts", "Rings 519`nHoodies 72`nScars 16", true])
            f.Push(["Other", "Gems 120`nKeys 108`nShards 27", true])
        } else
            f.Push(["Rewards since Start", "Gold        238.1M   Gems     46K`nScrolls     274      Epic     1178`nSerums      31       Mythical 12", false, "code"])
    }
    colW := (iw - 2 * 10) / 3
    row := []
    for fd in f {
        if (fd[3] && row.Length < 3) {
            row.Push(fd)
            if (row.Length = 3)
                DPRow(c, draw, row, x, &y, colW), row := []
            continue
        }
        if row.Length
            DPRow(c, draw, row, x, &y, colW), row := []
        if fd[3] {
            row.Push(fd)
            continue
        }
        if draw
            GpText(c, fd[1], x, y, iw, 16, 10.5, T, "Segoe UI Semibold", 0)
        y += 17
        lines := StrSplit(fd[2], "`n")
        if (fd.Length >= 4 && fd[4] = "code") {
            hh := lines.Length * 14 + 12
            if draw {
                GpRound(c, x, y, iw, hh, 4, "1E1F22", "1A1B1E")
                for i, ln in lines
                    GpText(c, ln, x + 8, y + 6 + (i - 1) * 14, iw - 16, 14, 9.5, B, F_NUM, 0)
            }
            y += hh + 8
        } else {
            for ln in lines {
                if draw
                    GpText(c, ln, x, y, iw, 15, 10.5, B, "Segoe UI", 0)
                y += 15
            }
            y += 8
        }
    }
    if row.Length
        DPRow(c, draw, row, x, &y, colW)
    if DShow("picture") {
        ph := iw * 9 / 16
        if draw {
            GpRound(c, x, y + 2, iw, ph, 6, "1E1F22")
            GpText(c, Chr(0xEB9F), x, y + 2, iw, ph - 20, 26, "4E5058", "Segoe MDL2 Assets", 1)
            GpText(c, "picture of the results screen", x, y + 2 + ph / 2 + 4, iw, 20, 10, MU, "Segoe UI", 1)
        }
        y += ph + 10
    }
    if draw
        GpText(c, APP_NAME " - keys + mouse only  •  Today at 11:25 am", x, y, iw, 14, 8.5, MU, "Segoe UI", 0)
    y += 16
    return y
}

; one row of up to 3 side-by-side fields; moves y below the tallest
DPRow(c, draw, row, x, &y, colW) {
    tallest := 0
    for i, fd in row {
        cx := x + (i - 1) * (colW + 10), cy := y
        if draw
            GpText(c, fd[1], cx, cy, colW, 16, 10.5, "F2F3F5", "Segoe UI Semibold", 0)
        cy += 17
        for part in StrSplit(fd[2], "`n")
            for ln in GpWrap(c, part, 10.5, "Segoe UI", colW, 4) {
                if draw
                    GpText(c, ln, cx, cy, colW + 4, 15, 10.5, "DBDEE1", "Segoe UI", 0)
                cy += 15
            }
        tallest := Max(tallest, cy - y)
    }
    y += tallest + 8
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


; The top line of Home: a status badge (Ready / Running / Paused / Stopped) and what it farms;
; how long it has been running on the right. Only redrawn when something on it changed.
UIHomeTop() {
    static lastSig := ""
    if !UI.homeTop
        return
    w := UI_CW - 48, h := 30
    col := FlareCol()
    st := G.running ? (G.paused ? "Paused" : "Running") : col = C_BAD ? "Stopped" : "Ready"
    tgt := TargetText(G.running ? G.mode : GAME_MODE)
    runT := G.startTick && G.running ? Lng("Running for {1}", FmtTime(A_TickCount - G.startTick)) : ""
    sig := UI.homeTop.Hwnd "|" st "|" col "|" tgt "|" runT "|" CurLang()
    if (sig = lastSig)
        return
    lastSig := sig
    c := GpCanvas(w, h, U_SURF)
    bt := Lng(st)
    bw := GpStatusPill(c, 0, 3, 24, bt, col, 12)
    rw := runT != "" ? GpTextW(c, runT, 12, "Segoe UI") + 8 : 0
    GpText(c, tgt, bw + 12, 0, w - bw - 12 - rw, h, 16, U_TEXT, F_UI, 0)
    if rw
        GpText(c, runT, w - rw, 0, rw, h, 12, U_MUTE, "Segoe UI", 2)
    UISetPic(UI.homeTop, GpDone(c))
}

; While farming: what it's doing, then this game's clock and the numbers (big, easy to skim).
UIHomeRun() {
    static lastSig := ""
    if (!UI.homeRun || !G.running)
        return
    w := UI_CW - 48, h := 66
    lim := Max(GameLimitMs() // 1000, 1)
    gs := G.hudAt ? (A_TickCount - G.hudAt) // 1000 : -1
    late := gs >= 0 && gs * 100 // lim >= 80
    msg := (G.paused ? Lng("Paused -") " " : "") TS(G.state) (G.forceRejoin ? "  " Lng("(a rejoin is coming up)") : "")
    nextRj := REJOIN_EVERY > 0 ? Max(REJOIN_EVERY - G.sinceRejoin, 0) : "-"
    sig := UI.homeRun.Hwnd "|" msg "|" gs "|" lim "|" G.missions "|" G.wins "|" G.fails "|" nextRj "|" CurLang()
    if (sig = lastSig)
        return
    lastSig := sig
    c := GpCanvas(w, h, U_SURF)
    GpText(c, msg, 0, 0, w, 22, 15, U_TEXT, F_UI, 0)
    first := 180, other := (w - first) / 4
    cols := [[gs >= 0 ? FmtMS(gs) : "-:--", Lng("This game") "  ·  " Lng("max {1}", FmtMS(lim)), late ? C_AMBER : U_TEXT]
           , [G.missions, Lng("games"), U_TEXT], [G.wins, Lng("won"), U_TEXT]
           , [G.fails, Lng("lost"), G.fails > 0 ? C_BAD : U_TEXT], [nextRj, Lng("to rejoin"), U_TEXT]]
    x := 0
    for i, cl in cols {
        cwid := i = 1 ? first : other
        GpText(c, String(cl[1]), x, 25, cwid, 26, 22, cl[3], F_NUM, 0)
        GpText(c, cl[2], x, 50, cwid - 6, 16, 11, U_BODY, "Segoe UI", 0)
        x += cwid
    }
    UISetPic(UI.homeRun, GpDone(c))
}

; The sentence under "Discord link": what to do when there's no link yet.
UIDiscordState() {
    if !SGC.Has("HookDesc")
        return
    UISet(SGC["HookDesc"], Lng(Trim(SGC["Webhook"].Value) = "" ? "No link yet - paste your Discord webhook link here." : "Paste your Discord webhook link here. It stays hidden as dots."))
}

; A note under a card: an info icon and a plain sentence (or two).
UINote(pg, x, y, w, h, text, hex := "") {
    UIDeco(pg, "icon", x + 2, y, 18, 20, {txt: Chr(0xE946), hex: U_MUTE})
    return UITxt(pg, x + 26, y + 1, w - 30, h, Lng(text), 9, hex = "" ? U_MUTE : hex)
}

; ---- states: off (disabled), busy, pressed --------------------------------------
UIOff(e) => e.HasOwnProp("off") && (e.off)()

; A click on a button that's off doesn't do it - the status line says why.
UIGate(e, fn, args*) {
    if UIOff(e) {
        if e.HasOwnProp("why")
            SetMsg((e.why)(), false)
        return
    }
    fn(args*)
}

; Make a button turn off when offFn() is true. whyFn() = the sentence a click on it shows.
UIGateOn(ctl, offFn, whyFn) {
    e := UI.btn[ctl.Hwnd]
    e.off := offFn, e.why := whyFn, e.wasOff := UIOff(e)
    UI.gated.Push(e)
    UIPaint(e, false)
}

; Redraw the buttons whose on / off changed.
UIGateTick() {
    for e in UI.gated {
        o := UIOff(e)
        if (o != e.wasOff) {
            e.wasOff := o
            UIPaint(e, UI.hover = e.ctrl.Hwnd)
        }
    }
}

; A button that is working (yellow edge, turning-arrows icon) until it's done. Paints right away,
; because the work after it blocks the window.
UIBusy(ctl, on) {
    if !ctl
        return
    UI.busyBtn := on ? ctl.Hwnd : 0
    UIPaint(UI.btn[ctl.Hwnd], false)
    DllCall("UpdateWindow", "Ptr", ctl.Hwnd)
}

UIMouseDown(wParam, lParam, msg, hwnd) {
    if (!SG || !UI.btn.Has(hwnd))
        return
    e := UI.btn[hwnd]
    if UIOff(e)
        return
    UI.down := hwnd, UI.hover := hwnd
    UIPaint(e, true)
    DllCall("UpdateWindow", "Ptr", hwnd)
}

UIMouseUp(*) {
    if !UI.down
        return
    was := UI.down
    UI.down := 0
    if UI.btn.Has(was)
        UIPaint(UI.btn[was], UI.hover = was)
}

; The flare colour of what Duck is doing: green farming, yellow paused, red stopped by a
; problem, grey idle.
FlareCol() {
    if (G.running && G.paused)
        return C_AMBER
    if G.running
        return C_GOOD
    if RegExMatch(G.state, "^(Stuck|Idle - fix)")
        return C_BAD
    return C_IDLE
}

; Colour a flare edge (a thin Text control), only when it changed.
; A 10 x 10 picture holding one status dot.
UIDotPic(ctl, col, bg) {
    if (!ctl || UI.colors.Get(ctl.Hwnd, "") = col)
        return
    UI.colors[ctl.Hwnd] := col
    c := GpCanvas(10, 10, bg)
    GpDot(c, 5, 5, 3.5, StatusTone(col, &_))
    UISetPic(ctl, GpDone(c))
}

UIFlare(ctl, col) {
    if (!ctl || UI.colors.Get(ctl.Hwnd, "") = col)
        return
    UI.colors[ctl.Hwnd] := col
    ctl.Opt("+Background" col)
    ctl.Redraw()
}


; true = no need to ask (already said yes to this build, or its pictures aren't there)
BuildOk(mode) {
    if !BUILD_ASK.Has(BuildKey(mode))           ; no build pictures for this one yet (Colossal Titan)
        return true
    b := BUILD_ASK[BuildKey(mode)]
    if BuildSaidYes(mode, b.id)
        return true
    for p in b.pics
        if HasFile(p[1])
            return false
    return true
}

; mode: "mission" or "raid". onYes: what to do after "Yes, I followed it" ("" = just close).
; shot: draw it off-screen (--shot).
BuildAsk(mode, onYes := "", shot := false) {
    static hooked := false
    if (RB.gui && RB.mode = mode && RB.key = BuildKey(mode)) {    ; already open: bring it to the front
        RB.onYes := onYes ? onYes : RB.onYes
        try WinActivate(RB.gui)
        return
    }
    BuildAskClose()
    havePic := false
    if BUILD_ASK.Has(BuildKey(mode))
        for p in BUILD_ASK[BuildKey(mode)].pics
            havePic := havePic || HasFile(p[1])
    if !havePic {                               ; no build pictures for this one yet
        if onYes
            onYes()
        else
            SetMsg(Lng("No build pictures for {1} yet.", StrTitle(RAID_NAME)), false)
        return
    }
    b := BUILD_ASK[BuildKey(mode)]
    W := 860, L := 28, CW := W - 2 * L
    where := mode = "raid" ? Lng("Raids") "  ·  " RaidTitle() : MissionWhere()
    g := Gui("+AlwaysOnTop -MaximizeBox -MinimizeBox", APP_NAME "  ·  " where)
    SetDuckIcon(g.Hwnd)
    g.BackColor := U_BASE
    g.MarginX := 0, g.MarginY := 0
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 35, "Int*", 0x0E0E0F, "Int", 4)
    g.OnEvent("Close", BuildAskClose)
    g.OnEvent("Escape", BuildAskClose)
    RB.gui := g, RB.mode := mode, RB.key := BuildKey(mode), RB.onYes := onYes, RB.btn := Map(), RB.hover := 0, RB.down := 0
    if !hooked {
        hooked := true
        OnMessage(0x201, RBMouseDown), OnMessage(0x203, RBMouseDown), OnMessage(0x202, RBMouseUp)
    }
    mh := b.HasOwnProp("paths") ? 58 : 0       ; the skill paths bar (raids) pushes the rest down
    np := b.pics.Length, tw := (CW - (np - 1) * 16) // np, th := 250, ty := 172 + mh, by := 466 + mh, H := by + 40 + 26
    ; the background: duck + which mode, the question, what to do, a line above the buttons
    c := GpCanvas(W, H, U_BASE)
    GpLogo(c, L, 24, 30)
    GpText(c, where, L + 40, 24, CW - 40, 30, 13, U_MUTE, UIFace(F_UI), 0)
    GpText(c, Lng("Did you follow the build as it is?"), L, 66, CW, 40, 26, U_TEXT, UIFace(F_HEAD), 0)
    GpText(c, Lng(b.why), L, 110, CW, 24, 14, U_BODY, "Segoe UI", 0)
    GpText(c, Lng("Click a picture to zoom in."), L, 134, CW, 24, 14, U_MUTE, "Segoe UI", 0)
    if mh {                                     ; SKILL PATHS  RIGHT · RIGHT · LEFT - in orange, can't be missed
        GpRound(c, L, 170, CW, 46, 10, "2B1A0C", U_ACC, 2)
        GpText(c, Chr(0xE7BA), L + 16, 170, 24, 46, 16, U_ACC, "Segoe MDL2 Assets", 1)
        GpText(c, Lng("Skill paths"), L + 50, 170, 150, 46, 15, U_ACC, UIFace(F_HEAD), 0)
        GpText(c, b.paths, L + 200, 170, CW - 220, 46, 18, U_TEXT, UIFace(F_HEAD), 0)
    }
    GpRound(c, L, by - 20, CW, 1, 0, U_LINE)
    nw := CW - 220 - 130 - 10 - 16
    GpText(c, Lng(b.page), L + 36, by + 22, nw - 36, 20, 12, U_MUTE, "Segoe UI", 0)
    bg := g.Add("Text", Format("x0 y0 w{} h{} +0xE +0x4000000", W, H))
    UISetPic(bg, GpDone(c))
    ; the two pictures, then the buttons
    for i, p in b.pics
        RBCtl(g, L + (i - 1) * (tw + 16), ty, tw, th, {kind: "thumb", pic: LangPic(p[1]), text: Lng(p[2])}, BuildZoom.Bind(i))
    RBCtl(g, L, by - 2, nw, 26, {kind: "never", text: Lng("Don't show this again")}, BuildNeverToggle)
    RBCtl(g, W - L - 220 - 10 - 130, by, 130, 40, {kind: "ghost", text: Lng("Not yet"), icon: ""}, BuildAskClose)
    RBCtl(g, W - L - 220, by, 220, 40, {kind: "ink", text: Lng("Yes, I followed it"), icon: Chr(0xE73E)}, BuildAskYes)
    if shot {
        g.Show("x-4000 y100 w" W " h" H " NoActivate")
        return
    }
    g.Show("w" W " h" H)
    SetTimer(RBHoverTick, 120)
}

; a clickable picture on the popup (the pictures drawn by RBDrawThumb, the buttons like the panel's)
RBCtl(g, x, y, w, h, e, fn) {
    ctl := g.Add("Text", Format("x{} y{} w{} h{} +0xE +0x100", x, y, w, h))
    e.ctrl := ctl, e.w := w, e.h := h, e.bgc := U_BASE
    RB.btn[ctl.Hwnd] := e
    ctl.OnEvent("Click", (*) => fn())
    RBPaint(e, false)
}

RBPaint(e, hover) => UISetPic(e.ctrl, e.kind = "thumb" ? RBDrawThumb(e, hover) : e.kind = "check" ? RBDrawCheck(e, hover)
    : e.kind = "never" ? RBDrawNever(e, hover) : e.kind = "dpart" ? RBDrawPart(e, hover) : UIDrawCtl(e, hover))

; "Don't show this again": a small tick box and its words (no frame)
RBDrawNever(e, hover) {
    c := GpCanvas(e.w, e.h, U_BASE)
    on := RB.never, by := (e.h - 20) // 2
    GpRound(c, 0, by, 20, 20, 5, on ? U_ACC : U_BASE, on ? U_ACC : hover ? U_ACC : U_LINE3, 1.5)
    if on
        GpText(c, Chr(0xE73E), 0, by, 20, 20, 11, "0E1311", "Segoe MDL2 Assets", 1)
    GpText(c, e.text, 36, 0, e.w - 36, e.h, 13, on || hover ? U_TEXT : U_BODY, UIFace(F_UI), 0)
    return GpDone(c)
}

BuildNeverToggle(*) => BuildNeverSet(!RB.never)
BuildNeverSet(v) {
    RB.never := v
    for hwnd, e in RB.btn
        if (e.kind = "never")
            RBPaint(e, RB.hover = hwnd)
}

; a picture in a dark box, its name and a magnifier underneath. Mouse on it: orange edge.
RBDrawThumb(e, hover) {
    c := GpCanvas(e.w, e.h, U_BASE)
    w := e.w, h := e.h, cap := 40
    down := hover && RB.down = e.ctrl.Hwnd
    GpRound(c, 0, 0, w, h, 10, U_SURF, down ? U_ACCD : hover ? U_ACC : U_LINE2, hover ? 2 : 1)
    GpRound(c, 8, 8, w - 16, h - cap - 8, 6, "050505")
    GpPicFit(c, e.pic, 12, 12, w - 24, h - cap - 16)
    GpText(c, Chr(0xE8A3), 14, h - cap, 20, cap, 13, hover ? U_ACC : U_MUTE, "Segoe MDL2 Assets", 1)
    GpText(c, e.text, 42, h - cap, w - 56, cap, 14, hover ? U_TEXT : U_BODY, UIFace(F_UI), 0)
    return GpDone(c)
}

; a picture file (kept in memory, so the file stays free), fitted and centred in x, y, w, h
GpPicFit(c, path, x, y, w, h) {
    img := GpImg(path)
    if !img {
        GpText(c, Lng("(file missing!)"), x, y, w, h, 13, C_BAD, "Segoe UI", 1)
        return
    }
    iw := 0, ih := 0
    DllCall("gdiplus\GdipGetImageWidth", "Ptr", img, "UInt*", &iw)
    DllCall("gdiplus\GdipGetImageHeight", "Ptr", img, "UInt*", &ih)
    s := Min(w / iw, h / ih)
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", c.gr, "Int", 7)
    DllCall("gdiplus\GdipDrawImageRect", "Ptr", c.gr, "Ptr", img, "Float", x + (w - iw * s) / 2, "Float", y + (h - ih * s) / 2
        , "Float", iw * s, "Float", ih * s)
}

GpImg(path) {
    static cache := Map()
    if cache.Has(path)
        return cache[path]
    GpStart()
    img := 0, f := 0, st := 0
    if (FileExist(path) || FileExist(path ".lock")) {
        if FileExist(path)
            DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", path, "Ptr*", &f)
        else {                                   ; a locked picture (share copies): unlocked in memory only
            try {
                raw := DuckUnlock(path ".lock")
                st := DllCall("shlwapi\SHCreateMemStream", "Ptr", raw, "UInt", raw.Size, "Ptr")
                if st
                    DllCall("gdiplus\GdipCreateBitmapFromStream", "Ptr", st, "Ptr*", &f)
            }
        }
        if f {
            ; copy the pixels into a new picture and let go of the file right away (a clone would keep
            ; the file locked, so it couldn't be replaced while Duck runs)
            iw := 0, ih := 0, gr := 0
            DllCall("gdiplus\GdipGetImageWidth", "Ptr", f, "UInt*", &iw)
            DllCall("gdiplus\GdipGetImageHeight", "Ptr", f, "UInt*", &ih)
            DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", iw, "Int", ih, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &img)
            DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", img, "Ptr*", &gr)
            DllCall("gdiplus\GdipDrawImageRectI", "Ptr", gr, "Ptr", f, "Int", 0, "Int", 0, "Int", iw, "Int", ih)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gr)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", f)
        }
        if st
            ObjRelease(st)
    }
    return cache[path] := img
}

; one picture as big as the screen allows (never bigger than it really is). Click or Esc closes it.
BuildZoom(i, shot := false) {
    try RB.zoom.Destroy()
    p := BUILD_ASK[RB.key].pics[i]
    img := GpImg(LangPic(p[1]))
    if !img
        return
    iw := 0, ih := 0
    DllCall("gdiplus\GdipGetImageWidth", "Ptr", img, "UInt*", &iw)
    DllCall("gdiplus\GdipGetImageHeight", "Ptr", img, "UInt*", &ih)
    MonitorGetWorkArea(, &ml, &mt, &mr, &mb)
    cap := 44
    s := Min(1, (mr - ml) * 0.94 / iw, ((mb - mt) * 0.88 - cap * UI_S) / ih)     ; real pixels
    w := Round(iw * s / UI_S), h := Round(ih * s / UI_S)                         ; panel units
    w := Max(w, 420)
    z := Gui("+AlwaysOnTop -MaximizeBox -MinimizeBox +Owner" RB.gui.Hwnd, APP_NAME "  ·  " Lng(p[2]))
    SetDuckIcon(z.Hwnd)
    z.BackColor := "050505"
    z.MarginX := 0, z.MarginY := 0
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", z.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", z.Hwnd, "Int", 35, "Int*", 0x0E0E0F, "Int", 4)
    c := GpCanvas(w, h + cap, "050505")
    GpPicFit(c, LangPic(p[1]), 0, 0, w, h)
    GpRound(c, 0, h, w, cap, 0, U_BASE)
    GpText(c, Lng("Click the picture or press Esc to close."), 0, h, w, cap, 13, U_MUTE, "Segoe UI", 1)
    pic := z.Add("Text", Format("x0 y0 w{} h{} +0xE +0x100", w, h + cap))
    UISetPic(pic, GpDone(c))
    close := (*) => (z.Destroy(), RB.zoom := "")
    pic.OnEvent("Click", close)
    z.OnEvent("Close", close)
    z.OnEvent("Escape", close)
    RB.zoom := z
    z.Show((shot ? "x-4000 y100 NoActivate " : "") "w" w " h" (h + cap))
}

; "Yes, I followed it" doesn't start anything yet: people clicked it without looking. Step 2 lists the
; build's must-haves; each one has to be ticked before "Yes, I'm sure" works.
BuildAskYes(*) {
    b := BUILD_ASK[RB.key]
    if (b.HasOwnProp("checks") && b.checks.Length)
        return BuildAskCheck()
    BuildAskSave()
}

; Step 2: "Are you really sure?" - one row per must-have, tick them all, then "Yes, I'm sure".
BuildAskCheck(shot := false) {
    b := BUILD_ASK[RB.key]
    mode := RB.mode, onYes := RB.onYes, old := RB.gui
    ox := "", oy := ""
    try WinGetPos(&ox, &oy, , , old)
    try RB.zoom.Destroy()
    W := 860, L := 28, CW := W - 2 * L
    where := mode = "raid" ? Lng("Raids") "  ·  " RaidTitle() : MissionWhere()
    g := Gui("+AlwaysOnTop -MaximizeBox -MinimizeBox", APP_NAME "  ·  " where)
    SetDuckIcon(g.Hwnd)
    g.BackColor := U_BASE
    g.MarginX := 0, g.MarginY := 0
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 35, "Int*", 0x0E0E0F, "Int", 4)
    g.OnEvent("Close", BuildAskClose)
    g.OnEvent("Escape", BuildAskClose)
    RB.gui := g, RB.zoom := "", RB.btn := Map(), RB.hover := 0, RB.down := 0, RB.ticks := Map()
    n := b.checks.Length, rowH := n > 6 ? 40 : n > 4 ? 44 : 54, gap := n > 6 ? 6 : n > 4 ? 8 : 10   ; (slimmer rows when there are many: 768p screens)
    ty := 172, by := ty + n * (rowH + gap) + 34, H := by + 40 + 26
    c := GpCanvas(W, H, U_BASE)
    GpLogo(c, L, 24, 30)
    GpText(c, where, L + 40, 24, CW - 40, 30, 13, U_MUTE, UIFace(F_UI), 0)
    GpText(c, Lng("Are you really sure?"), L, 66, CW, 40, 26, U_TEXT, UIFace(F_HEAD), 0)
    GpText(c, Lng("Tick each one only if it's true in your game right now."), L, 110, CW, 24, 14, U_BODY, "Segoe UI", 0)
    GpText(c, Lng("If one isn't the same, the recording won't line up and your games will fail."), L, 134, CW, 24, 14, C_AMBER, "Segoe UI", 0)
    GpRound(c, L, by - 20, CW, 1, 0, U_LINE)
    bg := g.Add("Text", Format("x0 y0 w{} h{} +0xE +0x4000000", W, H))
    UISetPic(bg, GpDone(c))
    for i, t in b.checks
        RBCtl(g, L, ty + (i - 1) * (rowH + gap), CW, rowH, {kind: "check", text: Lng(t), i: i}, BuildCheckToggle.Bind(i))
    nw := CW - 220 - 130 - 10 - 16
    g.SetFont("s9 c" U_MUTE, "Segoe UI")
    RB.note := g.Add("Text", Format("x{} y{} w{} h40 Background{}", L, by + 2, nw, U_BASE), BuildCheckNote())
    back := (*) => (nv := RB.never, BuildAskClose(), BuildAsk(mode, onYes), BuildNeverSet(nv))
    RBCtl(g, W - L - 220 - 10 - 130, by, 130, 40, {kind: "ghost", text: Lng("Back"), icon: ""}, back)
    RBCtl(g, W - L - 220, by, 220, 40, {kind: "ink", text: Lng("Yes, I'm sure"), icon: Chr(0xE73E)
        , off: () => RB.ticks.Count < BUILD_ASK[RB.key].checks.Length}, BuildCheckDone)
    for hwnd, e in RB.btn
        if (e.kind = "ink")
            RB.startE := e
    if shot {
        g.Show("x-4000 y100 w" W " h" H " NoActivate")
    } else {
        g.Show((ox != "" ? "x" ox " y" oy " " : "") "w" W " h" H)
        SetTimer(RBHoverTick, 120)
    }
    try old.Destroy()
}

; what's still missing, under the list
BuildCheckNote() {
    left := BUILD_ASK[RB.key].checks.Length - RB.ticks.Count
    return left ? Lng("Tick all {1} lines to go on.", BUILD_ASK[RB.key].checks.Length) : Lng("All ticked - thanks for checking!")
}

BuildCheckToggle(i, *) {
    if RB.ticks.Has(i)
        RB.ticks.Delete(i)
    else
        RB.ticks[i] := true
    for hwnd, e in RB.btn
        if (e.kind = "check" && e.i = i)
            RBPaint(e, RB.hover = hwnd)
    if IsObject(RB.startE)
        RBPaint(RB.startE, RB.hover = RB.startE.ctrl.Hwnd)
    done := RB.ticks.Count = BUILD_ASK[RB.key].checks.Length
    try RB.note.Opt("c" (done ? C_GOOD : U_MUTE))
    try RB.note.Value := BuildCheckNote()
}

BuildCheckDone(*) {
    if (RB.ticks.Count < BUILD_ASK[RB.key].checks.Length) {
        try RB.note.Opt("c" C_AMBER)
        try RB.note.Value := Lng("Not everything is ticked yet. Check your build in the game first.")
        return
    }
    BuildAskSave()
}

; a must-have row: a tick box and the sentence. Ticked = green edge and a green tick.
RBDrawCheck(e, hover) {
    on := RB.ticks.Has(e.i)
    c := GpCanvas(e.w, e.h, U_BASE)
    GpRound(c, 0, 0, e.w, e.h, 8, on ? U_SURF2 : U_SURF, on ? C_GOOD : hover ? U_ACC : U_LINE2, on || hover ? 2 : 1)
    by := (e.h - 26) // 2
    GpRound(c, 16, by, 26, 26, 6, on ? C_GOOD : U_BASE, on ? C_GOOD : hover ? U_ACC : U_LINE3, 1.5)
    if on
        GpText(c, Chr(0xE73E), 16, by, 26, 26, 14, "0E1311", "Segoe MDL2 Assets", 1)
    GpText(c, e.text, 58, 0, e.w - 74, e.h, 15, on ? U_TEXT : U_BODY, UIFace(F_UI), 0)
    return GpDone(c)
}

; Go on (start farming, if that's what opened the question). Only with "Don't show this again" ticked
; is it remembered - otherwise it asks again at the next Start.
BuildAskSave() {
    b := BUILD_ASK[RB.key]
    if (RB.never && !BuildSaidYes(RB.mode, b.id)) {   ; keep the other builds' answers too
        BUILD_OK[RB.mode] := (BUILD_OK[RB.mode] = "" ? "" : BUILD_OK[RB.mode] ",") b.id
        try IniWrite(BUILD_OK[RB.mode], INI_FILE, "Settings", b.key)
    }
    fn := RB.onYes
    BuildAskClose()
    if fn
        SetTimer(fn, -50)
}

BuildAskClose(*) {
    SetTimer(RBHoverTick, 0)
    try RB.zoom.Destroy()
    try RB.gui.Destroy()
    RB.gui := "", RB.zoom := "", RB.mode := "", RB.key := "", RB.btn := Map(), RB.hover := 0, RB.down := 0, RB.onYes := ""
    RB.ticks := Map(), RB.startE := "", RB.note := "", RB.never := false
}

; the pressed look and the mouse-over look on the popup (the panel has its own)
RBMouseDown(wParam, lParam, msg, hwnd) {
    if !RB.btn.Has(hwnd)
        return
    RB.down := hwnd, RB.hover := hwnd, UI.down := hwnd
    RBPaint(RB.btn[hwnd], true)
    DllCall("UpdateWindow", "Ptr", hwnd)
}

RBMouseUp(*) {
    if !RB.down
        return
    was := RB.down
    RB.down := 0
    if (UI.down = was)
        UI.down := 0
    if RB.btn.Has(was)
        RBPaint(RB.btn[was], RB.hover = was)
}

RBHoverTick() {
    if !RB.gui
        return SetTimer(RBHoverTick, 0)
    if (RB.down && !GetKeyState("LButton", "P"))
        RBMouseUp()
    MouseGetPos(, , &win, &ctl, 2)
    h := (win = RB.gui.Hwnd && ctl != "" && RB.btn.Has(ctl)) ? ctl : 0
    if (h = RB.hover)
        return
    old := RB.hover
    RB.hover := h
    if (old && RB.btn.Has(old))
        RBPaint(RB.btn[old], false)
    if h
        RBPaint(RB.btn[h], true)
}


; The little pictures on the Rejoin and Timers pages, drawn from the numbers set right now.
UISettingPics() {
    static last := ""
    if !UI.rjPic
        return
    sig := UI.rjPic.Hwnd "|" REJOIN_EVERY "|" MAX_REJOIN_TRIES "|" STOP_ON_FAILS "|" MISSION_TIMEOUT_MS "|" RAID_TIMEOUT_MS "|" LOAD_TIMEOUT_MS "|" REJOIN_TIMEOUT_MS "|" STUCK_MS "|" CurLang()
    if (sig = last)
        return
    last := sig
    w := UI_CW - 48
    game := (k) => ({t: Lng("Game {1}", k), fg: U_BODY, bg: U_SURF2, line: U_LINE2})
    more := {t: "…", fg: U_MUTE, bg: "", line: ""}
    ; Rejoin now and then: game 1, game 2, ..., game N, rejoin, game 1 ...
    c := GpCanvas(w, 66, U_SURF)
    n := REJOIN_EVERY
    if (n > 0) {
        items := n <= 3 ? [] : [game(1), game(2), more, game(n)]
        if (n <= 3)
            loop n
                items.Push(game(A_Index))
        items.Push({arrow: U_LINE3}, {t: Lng("Rejoin"), fg: U_TEXT, bg: U_SURF, line: U_ACC, icon: Chr(0xE72C), iconHex: U_ACC}
            , {arrow: U_LINE3}, {t: Lng("Game {1}", 1), fg: U_MUTE, bg: "", line: U_LINE2}, more)
        cap := Lng("It plays {1} games, joins a new game, then counts again.", n)
    } else {
        items := [game(1), game(2), game(3), game(4), more]
        cap := Lng("Off: it keeps playing. It only rejoins when it gets stuck.")
    }
    GpFlow(c, items, 18, w, 11.5)
    GpText(c, cap, 0, 40, w, 24, 11, U_MUTE, "Segoe UI", 0)
    UISetPic(UI.rjPic, GpDone(c))
    ; Max time for one game / raid: it starts -- 2:15 --> still going? it rejoins
    for pic in [[UI.mtPic, "Game starts", MISSION_TIMEOUT_MS], [UI.rtPic, "Raid starts", RAID_TIMEOUT_MS]] {
        if !pic[1]
            continue
        c := GpCanvas(400, 34, U_SURF)
        GpFlow(c, [{t: Lng(pic[2]), fg: U_BODY, bg: U_SURF2, line: U_LINE2, icon: Chr(0xE768), iconHex: U_MUTE}
                 , {wait: FmtMS(pic[3] // 1000)}
                 , {t: Lng("Still going? It rejoins"), fg: U_TEXT, bg: U_SURF, line: C_AMBER, icon: Chr(0xE72C), iconHex: C_AMBER}], 17, 400, 11)
        UISetPic(pic[1], GpDone(c))
    }
    ; Timers: what starts the clock -- N seconds --> what it does then
    timers := [[Chr(0xE768), "Presses Retry", LOAD_TIMEOUT_MS, "Not started? It rejoins"]
             , [Chr(0xE72C), "Starts joining back", REJOIN_TIMEOUT_MS, "Not in a game? 1 failed try"]
             , [Chr(0xE916), "Screen stays the same", STUCK_MS, "Restarts Roblox"]]
    for i, tm in timers {
        if (i > UI.timerPics.Length)
            break
        c := GpCanvas(w, 44, U_SURF)
        GpFlow(c, [{t: Lng(tm[2]), fg: U_BODY, bg: U_SURF2, line: U_LINE2, icon: tm[1], iconHex: U_MUTE}
                 , {wait: Lng("{1} s", tm[3] // 1000)}
                 , {t: Lng(tm[4]), fg: U_TEXT, bg: U_SURF, line: C_AMBER, icon: Chr(0xE7BA), iconHex: C_AMBER}], 22, w, 11.5)
        UISetPic(UI.timerPics[i], GpDone(c))
    }
}

; A row of labels for those pictures, centred on y. Items:
;   {t, fg, bg, line, icon?, iconHex?}  a rounded label     {arrow: hex}  a short arrow
;   {wait: "60 s"}                      a long arrow with the time on it (takes the room that's left)
; Shrinks the letters until the row fits in w.
GpFlow(c, items, y, w, px) {
    loop {
        need := 0, waits := 0
        for it in items {
            if it.HasOwnProp("arrow")
                need += 34
            else if it.HasOwnProp("wait")
                need += GpTextW(c, it.wait, px, F_UI) + 60, waits++
            else
                need += GpChipW(c, it, px) + 8
        }
        if (need <= w || px <= 9)
            break
        px -= 0.5
    }
    extra := waits ? (w - need) / waits : 0
    x := 0
    for it in items {
        if it.HasOwnProp("arrow") {
            GpArrowR(c, x + 6, x + 28, y, it.arrow)
            x += 34
        } else if it.HasOwnProp("wait") {
            ww := GpTextW(c, it.wait, px, F_UI) + 60 + extra
            GpArrowR(c, x + 4, x + ww - 4, y, U_LINE3)
            tw := GpTextW(c, it.wait, px, F_UI) + 14
            GpRound(c, x + (ww - tw) / 2, y - 11, tw, 22, 11, U_SURF)
            GpText(c, it.wait, x + (ww - tw) / 2, y - 11, tw, 22, px, U_TEXT, F_UI, 1)
            x += ww
        } else
            x += GpChip(c, it, x, y, px) + 8
    }
}

GpChipW(c, it, px) => GpTextW(c, it.t, px, F_UI) + (it.HasOwnProp("icon") ? px + 7 : 0) + (it.bg = "" && it.line = "" ? 4 : 20)

GpChip(c, it, x, y, px) {
    w := GpChipW(c, it, px), h := px + 14
    pad := it.bg = "" && it.line = "" ? 2 : 10
    if (it.bg != "" || it.line != "")
        GpRound(c, x, y - h / 2, w, h, h / 2, it.bg, it.line)
    ix := x + pad
    if it.HasOwnProp("icon") {
        GpText(c, it.icon, ix, y - h / 2, px + 4, h, px - 1, it.iconHex, "Segoe MDL2 Assets", 1)
        ix += px + 7
    }
    GpText(c, it.t, ix, y - h / 2, w - (ix - x) - pad + 4, h, px, it.fg, F_UI, 0)
    return w
}

GpArrowR(c, x1, x2, y, hex) {
    GpLines(c, hex, 1.6, x1, y, x2, y)
    GpLines(c, hex, 1.6, x2 - 6, y - 5, x2, y, x2 - 6, y + 5)
}

; ---- the quick tour ------------------------------------------------------------------------
; Shown the first time Duck starts, and when Start is pressed before it was read: what Duck is,
; the keys, what to do before Start, the small box, every page, and what it fixes by itself.
; The first time it can't be skipped: the close button and Esc do nothing, and Next waits a few
; seconds on each new page. App page > "Show the tour again" opens it any time (then it closes).
Tour(shot := false, *) {
    static hooked := false
    if TU.gui {
        try WinActivate(TU.gui)
        return
    }
    TU.must := !TOUR_DONE
    W := 860, H := 700
    ; a picture of the real small box, for the page about it
    TU.boxPic := A_Temp "\duck-tour-box-" CurLang() ".png"
    try {
        OVPaint(TU.boxPic)
        OVS.key := ""
    }
    g := Gui("+AlwaysOnTop -MaximizeBox -MinimizeBox", APP_NAME "  ·  " Lng("Quick tour"))
    SetDuckIcon(g.Hwnd)
    g.BackColor := U_BASE
    g.MarginX := 0, g.MarginY := 0
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 35, "Int*", 0x0E0E0F, "Int", 4)
    g.OnEvent("Close", TourClose)
    g.OnEvent("Escape", TourClose)
    TU.gui := g, TU.btn := Map(), TU.hover := 0, TU.down := 0, TU.seen := 0, TU.W := W, TU.H := H
    if !hooked {
        hooked := true
        OnMessage(0x201, TUMouseDown), OnMessage(0x203, TUMouseDown), OnMessage(0x202, TUMouseUp)
    }
    TU.bg := g.Add("Text", Format("x0 y0 w{} h{} +0xE +0x4000000", W, H))
    by := H - 64
    TU.back := TourBtn(g, W - 28 - 200 - 12 - 130, by, 130, 40, {kind: "ghost", text: Lng("Back"), icon: Chr(0xE72B), off: TourBackOff}, TourBack)
    TU.next := TourBtn(g, W - 28 - 200, by, 200, 40, {kind: "ink", text: Lng("Next"), icon: Chr(0xE72A), off: TourNextOff}, TourNext)
    TourShow(1)
    g.Show((shot ? "x-4000 y100 NoActivate " : "") "w" W " h" H)
    if !shot
        SetTimer(TourTick, 120)
}

TourBackOff() => TU.page <= 1
TourNextOff() => A_TickCount < TU.lockEnd

TourBtn(g, x, y, w, h, e, fn) {
    ctl := g.Add("Text", Format("x{} y{} w{} h{} +0xE +0x100", x, y, w, h))
    e.ctrl := ctl, e.w := w, e.h := h, e.bgc := U_BASE
    TU.btn[ctl.Hwnd] := e
    ctl.OnEvent("Click", (*) => fn())
    UISetPic(ctl, UIDrawCtl(e, false))
    return e
}

; Show page p. A page seen for the first time locks Next for 4 s (only while it must be read).
TourShow(p) {
    TU.page := p
    if (p > TU.seen) {
        TU.seen := p
        TU.lockEnd := TU.must ? A_TickCount + 4000 : 0
    } else
        TU.lockEnd := 0
    UISetPic(TU.bg, TourDraw(p))
    TourBtns()
}

TourBtns() {
    if !TU.gui
        return
    left := Ceil((TU.lockEnd - A_TickCount) / 1000)
    last := TU.page >= TOUR_PAGES
    TU.next.text := Lng(last ? "Let's farm!" : "Next") (left > 0 ? " (" left ")" : "")
    TU.next.icon := last ? Chr(0xE73E) : Chr(0xE72A)
    for e in [TU.back, TU.next]
        UISetPic(e.ctrl, UIDrawCtl(e, TU.hover = e.ctrl.Hwnd))
}

TourNext(*) {
    if (!TU.gui || A_TickCount < TU.lockEnd)
        return
    if (TU.page < TOUR_PAGES)
        return TourShow(TU.page + 1)
    global TOUR_DONE := true
    try IniWrite(TOUR_VERSION, INI_FILE, "Settings", "TourDone")
    TourEnd()
}

TourBack(*) {
    if (TU.gui && TU.page > 1)
        TourShow(TU.page - 1)
}

; The X / Esc: does nothing until the tour was read once (true = keep the window open).
TourClose(*) {
    if TU.must
        return true
    TourEnd()
}

TourEnd() {
    SetTimer(TourTick, 0)
    try TU.gui.Destroy()
    TU.gui := "", TU.btn := Map(), TU.hover := 0, TU.down := 0, TU.must := false
}

; every 1/8 s: the countdown on Next, and the mouse-over look
TourTick() {
    static lastLeft := -1
    if !TU.gui
        return SetTimer(TourTick, 0)
    left := Max(0, Ceil((TU.lockEnd - A_TickCount) / 1000))
    if (left != lastLeft) {
        lastLeft := left
        TourBtns()
    }
    if (TU.down && !GetKeyState("LButton", "P"))
        TUMouseUp()
    MouseGetPos(, , &win, &ctl, 2)
    h := (win = TU.gui.Hwnd && ctl != "" && TU.btn.Has(ctl)) ? ctl : 0
    if (h = TU.hover)
        return
    old := TU.hover
    TU.hover := h
    if (old && TU.btn.Has(old))
        UISetPic(TU.btn[old].ctrl, UIDrawCtl(TU.btn[old], false))
    if h
        UISetPic(TU.btn[h].ctrl, UIDrawCtl(TU.btn[h], true))
}

TUMouseDown(wParam, lParam, msg, hwnd) {
    if !TU.btn.Has(hwnd)
        return
    TU.down := hwnd, TU.hover := hwnd, UI.down := hwnd
    UISetPic(TU.btn[hwnd].ctrl, UIDrawCtl(TU.btn[hwnd], true))
    DllCall("UpdateWindow", "Ptr", hwnd)
}

TUMouseUp(*) {
    if !TU.down
        return
    was := TU.down
    TU.down := 0
    if (UI.down = was)
        UI.down := 0
    if TU.btn.Has(was)
        UISetPic(TU.btn[was].ctrl, UIDrawCtl(TU.btn[was], TU.hover = was))
}

; One page of the tour, drawn as one picture (the buttons sit on top of it).
; Rows: [mark, heading, sentence]. mark = an icon (one character), a number "1".."9", or {key: "F8"}.
TourDraw(p) {
    W := TU.W, H := TU.H, L := 28, CW := W - 2 * L
    ks := K("start"), kp := K("pause"), kx := K("stop"), kw := K("panel"), kh := K("hide")
    rows := [], body := "rows", rowH := 72
    switch TOUR_ORDER[p] {
        case "macro":                              ; no scripts: exactly how Duck plays (the mouse snapping too)
            title := Lng("No scripts - just a macro")
            sub := Lng("Duck plays from outside Roblox, like someone at your keyboard. This is everything it does:")
            rowH := 74
            rows := [[Chr(0xE962), "The mouse jumps to buttons", "Duck moves the cursor straight onto a button and clicks it. That's faster than a hand - a recorded macro does the same."]
                   , [Chr(0xE890), "It finds buttons by looking", "It checks the colours and words on your screen to see where things are, like your eyes do."]
                   , [Chr(0xE765), "It presses keys", "Skills, E and the rest are normal key presses, as if you pressed them."]
                   , [Chr(0xE8A5), "It reads Roblox's log file", "Only to notice when you got disconnected. Bloxstrap does the same."]
                   , [Chr(0xE7C4), "It brings Roblox to the front", Lng("Its keys and clicks only reach the window in front, like a real mouse. So before it clicks, it switches back to Roblox. Need your PC? Press {1} to pause first.", K("pause"))]
                   , [Chr(0xEA18), "No scripts, no injecting", "Nothing is injected into Roblox and no executor is used. Duck never touches the game's code or memory."]]
        case "worries":                            ; what players say when they see it (cursor snap, "game data")
            title := Lng("Heard it's an exploit?")
            sub := Lng("Some players think so when they see the cursor jump. Here's what's really going on.")
            body := "worries", rowH := 80
            rows := [[Chr(0xE962), "`"The cursor moves instantly`"", "Duck already knows where the button is, so it tells Windows to put the cursor there. A hand has to drag - Duck doesn't. That's speed, not cheating."]
                   , [Chr(0xE890), "`"It reads the game's data`"", "No. It only sees the picture on your screen - the same pixels you see. That's why it needs fullscreen 16:9: the buttons are always in the same place."]
                   , [Chr(0xE943), "`"AutoHotkey is a cheat`"", "AutoHotkey is a normal Windows program for keys and the mouse - not a cheat or an exploit. Duck is made with it. An AOTR game tester doesn't see AutoHotkey or Python as cheats either."]]
        case "allowed":                            ; is Duck allowed? what it does vs what exploits do
            title := Lng("Is Duck allowed?")
            sub := Lng("Duck is a macro, not an exploit. AOTR staff say macros aren't bannable.")
            body := "allowed"
        case "staff":                              ; the staff's own words (screenshots from the AOTR Discord)
            title := Lng("What the AOTR team says")
            sub := Lng("From the official AOTR Discord. If the rules ever change, staff said they'd warn everyone first.")
            body := "staff"
        case "screen":
            title := Lng("Your screen and language")
            sub := Lng("Duck is made for 16:9 screens. Other shapes may miss things.")
            body := "screen", rowH := 116
            rows := [[{pic: "fullscreen.jpg"}, "Fullscreen only", "Press F11 in Roblox. A window with borders won't work."]]
            rows2 := [[Chr(0xE7BA), "The small box checks it", "If something is wrong with your screen, the small box shows a yellow warning."]
                    , [Chr(0xE774), "Roblox in English", "Duck reads the words on your screen, so AOTR must show in English. Other languages can break rejoining, healing, daily rewards and the VIP code (farming and chests still work)."]]
        case 1:
            title := Lng("Hi! This is Duck")
            sub := Lng("A quick tour, so you know what you're looking at. It takes about a minute.")
            rowH := 116
            rows := [[{pic: "farms.jpg"}, "It farms for you", "It plays Attack on Titan Revolution again and again: Outskirts missions or the Female Titan raid."]
                   , [{pic: "watches.jpg"}, "It only watches the screen", "It looks at the game and presses keys and clicks, like you would."]
                   , [{pic: "fullscreen.jpg"}, "Fullscreen Roblox", "Make Roblox fullscreen with F11. It's made for 16:9 screens, like 1920x1080."]
                   , [{ico: Chr(0xE711)}, "One macro at a time", "Close InformaalTask and other macros before you start Duck."]]
        case 2:
            title := Lng("Your keys")
            sub := Lng("They work even while Roblox is in front. You can change them on the Keys page.")
            rows := [[{key: ks}, "Start farming", ""], [{key: kp}, "Pause, and go on again", ""], [{key: kx}, "Stop", ""]
                   , [{key: kw}, "Open or close this window", ""], [{key: kh}, "Hide or show the small box", ""]
                   , [{key: K("check")}, "Show what it sees (for fixing problems)", ""]]
            rowH := 56
        case 3:
            title := Lng("Before you press {1}", ks)
            sub := Lng("Do this every time you start farming.")
            rowH := 116
            rows := [[{pic: "title.jpg", n: 1}, "Open AOTR", "Open Attack on Titan Revolution in Roblox, fullscreen. The lobby or the main menu is fine - it finds its way."]
                   , [{pic: "pick.jpg", n: 2}, "Pick what to farm", "On the Home page, pick Missions or Raids."]
                   , [{pic: "build.jpg", n: 3}, "Use the same build", "Your perks and skills must match the recording. Duck shows you the build before the first start."]
                   , [{pic: "handsoff.jpg", n: 4}, "Hands off", Lng("Don't use the mouse or keyboard while it farms. Press {1} first if you need your PC.", kp)]]
        case 4:
            title := Lng("The small box")
            sub := Lng("While Duck runs, this box sits in the top-right corner of your screen.")
            body := "box", rowH := 68
            rows := [[Chr(0xE768), "What it's doing", "Ready, Farming or Paused, and what it's doing right now."]
                   , [Chr(0xE916), "This game", "How long this game has taken, and the most it may take."]
                   , [Chr(0xE7C1), "Games and rewards", "Games played, won and lost, and what you got since Start."]
                   , [Chr(0xE765), "Its keys", "The keys along the bottom are the ones from the last page."]
                   , [Chr(0xED1A), "Hide it", Lng("{1} hides it, or tucks it to the side of the screen.", kh)]]
        case 5:
            title := Lng("This window, page by page")
            sub := Lng("Press {1} to open it. Changes save by themselves.", kw)
            body := "pages"
        case 6:
            title := Lng("It looks after itself")
            sub := Lng("You can leave it running. When something goes wrong, it fixes it by itself.")
            body := "cards"                        ; pictures from real games (tour folder)
            rows := [["stuck.jpg", "Stuck or crashed", "It joins back by itself, and restarts Roblox if it has to."]
                   , ["injuries.jpg", "Injuries", "It heals your injuries before the next game."]
                   , ["kick.jpg", "Someone joins your game", "It kicks them, so they can't break your run."]
                   , ["vip.jpg", "VIP server", "Put your VIP code on the Rejoin page for +5% luck."]
                   , ["daily.jpg", "Daily rewards", "It claims your daily reward, then plays on."]
                   , ["chests.jpg", "Raid chests", "It opens every chest and counts what you got."]]
        default:
            title := Lng("You're ready!")
            sub := Lng("Open AOTR, make it fullscreen and press {1}. Have fun farming!", ks)
            rowH := 116
            rows := [[{pic: "discord.jpg"}, "Discord", "Get updates with your rewards, and a message when something goes wrong. Set it up on the Discord page."]
                   , [{pic: "again.jpg"}, "Want to see this again?", "Press Show the tour again on the App page."]
                   , [{ico: Chr(0xE7BA)}, "Something looks wrong?", Lng("Press {1} to stop. Duck keeps pictures and notes in its debug folder that help fix it.", kx)]
                   , [{pic: "informaal.jpg"}, "Already use InformaalTask?", "On the Discord page, press Copy from InformaalTask to use the same Discord link."]]
    }
    c := GpCanvas(W, H, U_BASE)
    GpLogo(c, L, 22, 28)
    GpText(c, Lng("Quick tour"), L + 38, 22, 300, 28, 13, U_MUTE, UIFace(F_UI), 0)
    GpText(c, p " / " TOUR_PAGES, W - L - 100, 22, 100, 28, 13, U_MUTE, F_NUM, 2)
    GpText(c, title, L, 58, CW, 40, 26, U_TEXT, UIFace(F_HEAD), 0)
    for ln, tl in GpWrap(c, sub, 14, "Segoe UI", CW, 2)
        GpText(c, tl, L, 100 + (ln - 1) * 20, CW, 20, 14, U_BODY, "Segoe UI", 0)
    top := 150
    if (body = "box") {
        GpRound(c, L, top, 316, 352, 10, U_SURF)
        if FileExist(TU.boxPic)
            GpPicFit(c, TU.boxPic, L + 8, top + 8, 300, 336)
        TourRows(c, rows, L + 340, top, CW - 340, rowH)
    } else if (body = "allowed") {
        TourAllowed(c, L, top, CW)
    } else if (body = "staff") {
        TourStaff(c, L, top, CW)
    } else if (body = "worries") {             ; the answers, then the game tester's own words
        TourRows(c, rows, L, top, CW, rowH)
        gy := top + rows.Length * rowH + 6
        TourStaffPic(c, "staff-geo-1.jpg", "geo", "AOTR game tester", L, gy, 397, 81)
        TourStaffPic(c, "staff-geo-2.jpg", "geo", "AOTR game tester", L + CW - 385, gy, 385, 89)
    } else if (body = "screen") {
        TourScreens(c, L, top, CW)
        TourRows(c, rows, L, top + 222, CW, rowH)
        TourRows(c, rows2, L, top + 222 + rowH, CW, 62)     ; two icon rows: the box's check, English only
    } else if (body = "cards") {                ; 3 x 2: a real picture, what happened, what Duck does
        colW := (CW - 32) // 3
        for i, r in rows {
            x := L + Mod(i - 1, 3) * (colW + 16), y := top + ((i - 1) // 3) * 232
            GpRound(c, x, y, colW, 218, 10, U_SURF)
            GpRound(c, x + 8, y + 8, colW - 16, 136, 6, "050505")
            GpPicFit(c, TourPic(r[1]), x + 8, y + 8, colW - 16, 136)
            GpRound(c, x + 8, y + 8, colW - 16, 136, 6, "", U_LINE2)
            GpText(c, Lng(r[2]), x + 12, y + 150, colW - 24, 22, 14, U_TEXT, UIFace(F_UI), 0)
            for ln, tl in GpWrap(c, Lng(r[3]), 11.5, "Segoe UI", colW - 24, 2)
                GpText(c, tl, x + 12, y + 174 + (ln - 1) * 17, colW - 24, 18, 11.5, U_BODY, "Segoe UI", 0)
        }
    } else if (body = "pages") {
        colW := (CW - 24) // 2
        for i, pgi in UI_PAGES {
            x := L + Mod(i - 1, 2) * (colW + 24), y := top + ((i - 1) // 2) * 58
            GpRound(c, x, y, colW, 50, 8, U_SURF)
            GpText(c, pgi[3], x + 10, y, 30, 50, 15, U_ACC, "Segoe MDL2 Assets", 1)
            GpText(c, Lng(pgi[2]), x + 48, y + 5, colW - 58, 20, 13.5, U_TEXT, UIFace(F_UI), 0)
            GpText(c, GpWrap(c, Lng(pgi[4]), 11, "Segoe UI", colW - 58, 1)[1], x + 48, y + 26, colW - 58, 18, 11, U_BODY, "Segoe UI", 0)
        }
    } else
        TourRows(c, rows, L, top, CW, rowH)
    ; the line above the buttons, a dot per page, and (the first time) why Next waits
    by := H - 64
    GpRound(c, L, by - 20, CW, 1, 0, U_LINE)
    loop TOUR_PAGES
        GpDot(c, L + 6 + (A_Index - 1) * 18, by + 20, A_Index = p ? 5 : 3.5, A_Index = p ? U_ACC : A_Index <= TU.seen ? U_LINE3 : U_LINE2)
    if TU.must {
        hx := L + TOUR_PAGES * 18 + 14, hw := W - 28 - 200 - 12 - 130 - 16 - hx
        for ln, tl in GpWrap(c, Lng("Read each page. Next unlocks after a few seconds."), 11, "Segoe UI", hw, 2)
            GpText(c, tl, hx, by + 2 + (ln - 1) * 17, hw, 18, 11, U_MUTE, "Segoe UI", 0)
    }
    return GpDone(c)
}

; A picture in the language Duck shows (mission-build-swaps-fil.png ...) if there is one, else the English one.
LangPic(path) {
    SplitPath(path, , &dir, &ext, &stem)
    own := dir "\" stem "-" CurLang() "." ext
    return HasFile(own) ? own : path
}

; A tour picture in the language Duck shows (pick-fil.jpg ...) if there is one, else the English one.
TourPic(name) {
    SplitPath(name, , , &ext, &stem)
    own := A_ScriptDir "\tour\" stem "-" CurLang() "." ext
    return HasFile(own) ? own : A_ScriptDir "\tour\" name
}

; Tour page "Your screen": screen shapes that work (16:9) and don't, and Windows scaling.
TourScreens(c, x, y, w) {
    GpText(c, Lng("Screen size"), x, y, w, 22, 14, U_TEXT, UIFace(F_UI), 0)
    scr := [["1920x1080", 16 / 9, 2], ["2560x1440", 16 / 9, 1], ["3840x2160", 16 / 9, 1], ["1366x768", 16 / 9, 1]
          , ["1280x1024", 5 / 4, 0], ["2560x1080", 21 / 9, 0]]          ; 2 = best, 1 = works, 0 = no
    sx := x, sh := 62
    for it in scr {
        sw := Round(sh * it[2])
        ok := it[3] > 0
        GpRound(c, sx, y + 30, sw, sh, 6, ok ? U_SURF2 : "1C1414", it[3] = 2 ? U_ACC : ok ? U_LINE3 : C_BAD, it[3] = 2 ? 2 : 1.2)
        GpRound(c, sx + sw / 2 - 10, y + 30 + sh + 2, 20, 4, 2, ok ? U_LINE3 : U_LINE2)          ; the stand
        GpText(c, it[1], sx, y + 30, sw, sh, 11.5, ok ? U_TEXT : U_MUTE, F_NUM, 1)
        lab := it[3] = 2 ? Lng("Best") : ok ? Lng("Works") : Lng("Not 16:9")
        GpText(c, (ok ? Chr(0x2713) : Chr(0x2717)) " " lab, sx - 10, y + 30 + sh + 10, sw + 20, 20, 11.5
            , it[3] = 2 ? U_ACC : ok ? C_GOOD : C_BAD, UIFace(F_UI), 1)
        sx += sw + 14
    }
    y2 := y + 140
    GpText(c, Lng("Windows scaling"), x, y2, w, 22, 14, U_TEXT, UIFace(F_UI), 0)
    cx := x
    for pc in ["100%", "125%", "150%", "175%"] {
        GpRound(c, cx, y2 + 30, 86, 28, 14, U_SURF2, U_LINE3)
        GpText(c, Chr(0x2713) " " pc, cx, y2 + 30, 86, 28, 12, C_GOOD, F_UI, 1)
        cx += 96
    }
    GpText(c, Lng("Any is fine. Duck reads the real screen."), cx + 8, y2 + 30, w - (cx - x) - 8, 28, 12, U_BODY, "Segoe UI", 0)
}

; Tour page "Is Duck allowed?": what Duck does next to what exploits do, then i2i's (Dani's) own words.
TourAllowed(c, x, y, w) {
    colW := (w - 16) // 2
    sides := [["What Duck does", C_GOOD, Chr(0x2713), ["Presses keys and clicks, like your hands"
                , "Looks at the screen, like your eyes", "Reads Roblox's log file to notice disconnects"]]
            , ["What exploits do - Duck doesn't", C_BAD, Chr(0x2717), ["Put code inside Roblox"
                , "Read or change the game's memory", "Teleport, auto-kill and other things hands can't do"]]]
    for i, sd in sides {
        cx := x + (i - 1) * (colW + 16)
        GpRaised(c, cx, y, colW, 130, 10, U_SURF, U_LINE2, U_RIM)
        TourFitText(c, Lng(sd[1]), cx + 18, y + 10, colW - 30, 26, 14.5, U_TEXT, UIFace(F_UI))
        for j, ln in sd[4] {
            ly := y + 44 + (j - 1) * 27
            GpText(c, sd[3], cx + 18, ly, 20, 24, 14, sd[2], "Segoe UI Symbol", 0)
            TourFitText(c, Lng(ln), cx + 42, ly, colW - 54, 24, 12.5, U_BODY, "Segoe UI")
        }
    }
    py := y + 148, rx := x + w - 360
    TourStaffPic(c, "staff-i2i-1.jpg", "i2i (Dani)", "AOTR senior moderator", x, py, 430, 176)
    TourStaffPic(c, "staff-i2i-2.jpg", "i2i (Dani)", "AOTR senior moderator", rx, py, 360, 105)
    for ln, tl in GpWrap(c, Lng("Duck's maker can't promise the rules will never change. Use it at your own risk."), 12, "Segoe UI", 360, 3)
        GpText(c, tl, rx, py + 24 + 105 + 14 + (ln - 1) * 18, 360, 18, 12, U_MUTE, "Segoe UI", 0)
}

; Tour page "What the AOTR team says": two more staff screenshots + the leaderboard rule.
TourStaff(c, x, y, w) {
    TourStaffPic(c, "staff-nad.jpg", "nad boyega", "AOTR moderator", x, y, 783, 215)
    y2 := y + 24 + 215 + 10
    TourStaffPic(c, "staff-tartine.jpg", "Tartine Slow Dancer", "AOTR Discord", x, y2, 792, 121)
    by := y2 + 24 + 121 + 8
    GpRound(c, x, by, w, 50, 8, C_AMBERBG, "50" C_AMBER)
    GpText(c, Chr(0xE7BA), x + 12, by, 30, 50, 16, C_AMBER, "Segoe MDL2 Assets", 1)
    head := Lng("Leaderboard")
    hw := GpTextW(c, head, 14, UIFace(F_UI)) + 14
    GpText(c, head, x + 52, by, hw, 50, 14, U_TEXT, UIFace(F_UI), 0)
    tw := w - (52 + hw) - 14
    lines := GpWrap(c, Lng("Using a macro to climb the leaderboard can get you taken off the leaderboard. Your account isn't banned for it."), 12, "Segoe UI", tw, 2)
    for ln, tl in lines
        GpText(c, tl, x + 52 + hw, by + (50 - lines.Length * 17) / 2 + (ln - 1) * 17, tw, 17, 12, U_BODY, "Segoe UI", 0)
}

; A Discord screenshot with who said it above it ("name · role"). The picture is drawn at w x h.
TourStaffPic(c, pic, who, role, x, y, w, h) {
    ; name, dot and role drawn apart: an Arabic role mixed into one string with a Latin name gets reordered
    nw := GpTextW(c, who "  ·  ", 12, UIFace(F_UI))
    GpText(c, who "  ·  ", x, y, nw + 4, 20, 12, U_MUTE, UIFace(F_UI), 0)
    roleTxt := Lng(role), roleW := GpTextW(c, roleTxt, 12, UIFace(F_UI)) + 6
    GpText(c, roleTxt, x + nw, y, Min(roleW, w - nw), 20, 12, U_MUTE, UIFace(F_UI), 0)
    GpRound(c, x, y + 24, w, h, 6, "313338")
    GpPicFit(c, TourPic(pic), x, y + 24, w, h)
    GpRound(c, x, y + 24, w, h, 6, "", U_LINE2)
}

; One line of text, made a little smaller if it doesn't fit (longer languages).
TourFitText(c, txt, x, y, w, h, px, hex, face := "Segoe UI") {
    while (px > 10 && GpTextW(c, txt, px, face) > w)
        px -= 0.5
    GpText(c, txt, x, y, w, h, px, hex, face, 0)
}

TourRows(c, rows, x, y, w, rowH) {
    for i, r in rows {
        ry := y + (i - 1) * rowH
        mark := r[1], head := Lng(r[2]), txt := r[3] = "" ? "" : Lng(r[3])
        if (IsObject(mark) && !mark.HasOwnProp("key")) {    ; a picture from a real game (tour folder), or a big icon
            GpRound(c, x, ry, 192, 108, 6, "050505")
            if mark.HasOwnProp("pic")
                GpPicFit(c, TourPic(mark.pic), x, ry, 192, 108)
            else
                GpText(c, mark.ico, x, ry, 192, 108, 34, U_ACC, "Segoe MDL2 Assets", 1)
            GpRound(c, x, ry, 192, 108, 6, "", U_LINE2)
            if (mark.HasOwnProp("n") && mark.n) {           ; the step number on the picture
                GpDot(c, x + 18, ry + 18, 13, U_ACC)
                GpText(c, mark.n, x + 5, ry + 5, 26, 26, 13, U_INKD, F_UI, 1)
            }
            tx := x + 212, ry += 22                         ; the words next to the middle of the picture
        } else if IsObject(mark) {                 ; a key cap
            kw := Max(56, GpTextW(c, mark.key, 13, F_UI) + 22)
            GpRound(c, x, ry + 8, kw, 32, 5, "070A09")
            GpRound(c, x, ry + 5, kw, 32, 5, U_SURF2, U_LINE3)
            GpText(c, mark.key, x, ry + 5, kw, 32, 13, U_TEXT, F_UI, 1)
            tx := x + 84
        } else if RegExMatch(mark, "^\d$") {        ; a step number
            GpDot(c, x + 20, ry + 20, 17, U_ACC)
            GpText(c, mark, x + 3, ry + 3, 34, 34, 15, U_INKD, F_UI, 1)
            tx := x + 54
        } else {                                    ; an icon
            GpDot(c, x + 20, ry + 20, 20, U_SURF2)
            GpText(c, mark, x, ry, 40, 40, 15, U_ACC, "Segoe MDL2 Assets", 1)
            tx := x + 54
        }
        tw := w - (tx - x)
        if (txt = "") {
            GpText(c, head, tx, ry + 7, tw, 30, 15, U_TEXT, UIFace(F_UI), 0)
            continue
        }
        GpText(c, head, tx, ry, tw, 22, 15, U_TEXT, UIFace(F_UI), 0)
        for ln, tl in GpWrap(c, txt, 12.5, "Segoe UI", tw, 2)
            GpText(c, tl, tx, ry + 24 + (ln - 1) * 18, tw, 18, 12.5, U_BODY, "Segoe UI", 0)
    }
}

; ---- "How do I get this link?" -----------------------------------------------------
; Six steps for making a Discord webhook, each with a small drawing of the thing to click in
; Discord (plain grey shapes, the part to click outlined in orange). Discord's own button
; names stay in English, the way Discord shows them.

HookHelp(shot := false, *) => SetupGuide("hook", shot)
BotGuide(shot := false, *) => SetupGuide("bot", shot)

; A setup guide window: numbered steps, each with a short sentence and a small drawing of the
; thing to click (HookStepPic / BotStepPic). kind: "hook" (Discord link) or "bot" (Discord control).
SetupGuide(kind, shot := false) {
    static hooked := false
    if HB.gui {
        if (HB.kind = kind) {
            try WinActivate(HB.gui)
            return
        }
        HookHelpClose()
    }
    if (kind = "bot") {
        title := "Set up Discord control"
        sub := "A bot lets you start and stop Duck by typing in a Discord channel. It takes about 5 minutes."
        note := "Keep the bot token secret. Anyone who has it can use your bot."
        steps := ["Go to discord.com/developers and click New Application. Name it Duck."
                , "Click Bot on the left. Turn on Message Content Intent and press Save Changes."
                , "On the same page press Reset Token, then Copy. Paste it in Bot token."
                , "Click OAuth2 on the left. Under Scopes, tick bot."
                , "Under Bot Permissions, tick these 5 boxes."
                , "Copy the link at the bottom. Open it, pick your server, press Authorize."
                , "In Discord settings: Advanced, turn on Developer Mode. Right-click your channel: Copy Channel ID."
                , "Paste it in Channel ID. Turn on Listen for commands, then press Test the bot."]
        W := 1040, cols := 4, rowH := 196
    } else {
        title := "Make your Discord link"
        sub := "This link lets Duck send messages to one of your channels. It takes a minute."
        note := "You need to own the server, or be an admin there."
        steps := ["In your server, right-click the channel for updates. Click Edit Channel."
                , "On the left, click Integrations."
                , "Click Webhooks, then New Webhook."
                , "Click the new webhook. You can name it Duck."
                , "Click Copy Webhook URL."
                , "Paste it in Discord link. Then press Send a test message."]
        W := 860, cols := 3, rowH := 180
    }
    L := 28, CW := W - 2 * L
    g := Gui("+AlwaysOnTop -MaximizeBox -MinimizeBox" (SG ? " +Owner" SG.Hwnd : ""), APP_NAME "  ·  " Lng(title))
    SetDuckIcon(g.Hwnd)
    g.BackColor := U_BASE
    g.MarginX := 0, g.MarginY := 0
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 35, "Int*", 0x0E0E0F, "Int", 4)
    g.OnEvent("Close", HookHelpClose)
    g.OnEvent("Escape", HookHelpClose)
    HB.gui := g, HB.kind := kind, HB.btn := Map(), HB.hover := 0, HB.down := 0
    if !hooked {
        hooked := true
        OnMessage(0x201, HBMouseDown), OnMessage(0x203, HBMouseDown), OnMessage(0x202, HBMouseUp)
    }
    rows := Ceil(steps.Length / cols)
    colW := (CW - (cols - 1) * 16) // cols, top := 104, by := top + rows * rowH + (rows - 1) * 16 + 32, H := by + 40 + 24
    c := GpCanvas(W, H, U_BASE)
    GpText(c, Lng(title), L, 22, CW, 36, 24, U_TEXT, UIFace(F_HEAD), 0)
    GpText(c, Lng(sub), L, 60, CW, 24, 13, U_BODY, "Segoe UI", 0)
    for i, s in steps {
        x := L + Mod(i - 1, cols) * (colW + 16), y := top + (i - 1) // cols * (rowH + 16)
        GpRound(c, x, y, colW, rowH, 10, U_SURF)
        GpDot(c, x + 24, y + 26, 13, U_ACC)
        GpText(c, i, x + 11, y + 13, 26, 26, 13, U_INKD, F_UI, 1)
        for k, tl in GpWrap(c, Lng(s), 11.5, "Segoe UI", colW - 60, 4)
            GpText(c, tl, x + 46, y + 10 + (k - 1) * 18, colW - 56, 18, 11.5, U_TEXT, "Segoe UI", 0)
        if (kind = "bot")
            BotStepPic(c, i, x + 12, y + rowH - 108, colW - 24, 96)
        else
            HookStepPic(c, i, x + 12, y + rowH - 108, colW - 24, 96)
    }
    GpRound(c, L, by - 20, CW, 1, 0, U_LINE)
    GpText(c, Lng(note), L, by, CW - 200, 40, 12, kind = "bot" ? C_AMBER : U_MUTE, "Segoe UI", 0)
    bg := g.Add("Text", Format("x0 y0 w{} h{} +0xE +0x4000000", W, H))
    UISetPic(bg, GpDone(c))
    ctl := g.Add("Text", Format("x{} y{} w{} h{} +0xE +0x100", W - L - 180, by, 180, 40))
    e := {kind: "ink", text: Lng("Got it"), icon: Chr(0xE73E), ctrl: ctl, w: 180, h: 40, bgc: U_BASE}
    HB.btn[ctl.Hwnd] := e
    ctl.OnEvent("Click", HookHelpClose)
    UISetPic(ctl, UIDrawCtl(e, false))
    if shot {
        g.Show("x-4000 y100 w" W " h" H " NoActivate")
        return
    }
    g.Show("w" W " h" H)
    SetTimer(HBHoverTick, 120)
}

; The little drawing for bot step i, like HookStepPic: grey pieces of the Discord developer site
; and Discord, the part to click outlined in orange.
BotStepPic(c, i, x, y, w, h) {
    BG := "1E1F22", PANEL := "2B2D31", TXT := "DBDEE1", DIM := "949BA4", BLURPLE := "5865F2", GREEN := "23A55A"
    GpRound(c, x, y, w, h, 8, BG)
    ; the part to click: an orange outline, and a number badge when there is more than one (n = which first)
    pick := (px, py, pw, ph, n := 0) => (GpRound(c, px - 2, py - 2, pw + 4, ph + 4, 7, "", U_ACC, 2)
        , n ? (GpDot(c, px + pw + 1, py - 1, 9.5, U_ACC), GpText(c, n, px + pw - 9, py - 11, 20, 20, 10.5, U_INKD, F_UI, 1)) : 0)
    btn := (px, py, pw, label, fill) => (GpRound(c, px, py, pw, 24, 4, fill)
        , GpText(c, label, px, py, pw, 24, 9.5, "FFFFFF", "Segoe UI Semibold", 1))
    tick := (px, py, label, on) => (GpRound(c, px, py + 2, 12, 12, 3, on ? BLURPLE : "", on ? "" : DIM)
        , on ? GpLines(c, "FFFFFF", 1.6, px + 3, py + 8, px + 5.5, py + 10.5, px + 9.5, py + 5) : 0
        , GpText(c, label, px + 18, py, w - 40, 16, 9, on ? TXT : DIM, "Segoe UI", 0))
    toggle := (px, py) => (GpRound(c, px, py, 34, 18, 9, GREEN), GpDot(c, px + 25, py + 9, 6.5, "FFFFFF"))
    switch i {
        case 1:                                   ; developer site: New Application
            GpText(c, "Applications", x + 12, y + 10, w - 20, 22, 12.5, TXT, "Segoe UI Semibold", 0)
            btn(x + w - 132, y + 52, 120, "New Application", BLURPLE)
            pick(x + w - 132, y + 52, 120, 24)
        case 2:                                   ; Bot: Message Content Intent on, Save Changes
            GpText(c, "MESSAGE CONTENT INTENT", x + 12, y + 14, w - 70, 16, 8.5, TXT, "Segoe UI Semibold", 0)
            toggle(x + w - 50, y + 12)
            pick(x + w - 50, y + 12, 34, 18, 1)
            btn(x + w - 116, y + 58, 104, "Save Changes", GREEN)
            pick(x + w - 116, y + 58, 104, 24, 2)
        case 3:                                   ; Bot: Reset Token, Copy
            GpText(c, "TOKEN", x + 12, y + 10, 80, 16, 8.5, DIM, "Segoe UI Semibold", 0)
            GpRound(c, x + 12, y + 30, w - 24, 22, 4, PANEL)
            GpText(c, "••••••••••••••••••••", x + 20, y + 30, w - 40, 22, 9, DIM, "Segoe UI", 0)
            btn(x + 12, y + 62, 92, "Reset Token", BLURPLE)
            btn(x + 112, y + 62, 56, "Copy", "4E5058")
            pick(x + 12, y + 62, 92, 24, 1), pick(x + 112, y + 62, 56, 24, 2)
        case 4:                                   ; OAuth2 > URL Generator: scope "bot"
            GpText(c, "SCOPES", x + 12, y + 8, 80, 16, 8.5, DIM, "Segoe UI Semibold", 0)
            tick(x + 14, y + 28, "identify", false)
            tick(x + 14, y + 48, "bot", true)
            pick(x + 12, y + 48, 60, 16)
            tick(x + 14, y + 68, "applications.commands", false)
        case 5:                                   ; the 5 permissions
            GpText(c, "BOT PERMISSIONS", x + 12, y + 4, w - 20, 14, 8, DIM, "Segoe UI Semibold", 0)
            for k, p in ["View Channels", "Send Messages", "Embed Links", "Attach Files", "Read Message History"]
                tick(x + 14, y + 19 + (k - 1) * 15, p, true)
        case 6:                                   ; the made link: Copy, then Authorize
            GpText(c, "GENERATED URL", x + 12, y + 8, w - 20, 14, 8, DIM, "Segoe UI Semibold", 0)
            GpRound(c, x + 12, y + 26, w - 84, 22, 4, PANEL)
            GpText(c, "https://discord.com/oauth2/…", x + 18, y + 26, w - 96, 22, 8.5, DIM, "Segoe UI", 0)
            btn(x + w - 66, y + 25, 54, "Copy", BLURPLE)
            pick(x + w - 66, y + 25, 54, 24, 1)
            btn(x + w - 100, y + 62, 88, "Authorize", BLURPLE)
            pick(x + w - 100, y + 62, 88, 24, 2)
        case 7:                                   ; Developer Mode on, then Copy Channel ID
            GpText(c, "Developer Mode", x + 12, y + 10, w - 70, 18, 10.5, TXT, "Segoe UI", 0)
            toggle(x + w - 50, y + 10)
            pick(x + w - 50, y + 10, 34, 18, 1)
            GpRound(c, x + 12, y + 50, w - 24, 34, 6, PANEL)
            GpRound(c, x + 18, y + 55, w - 36, 24, 4, "3A3C42")
            GpText(c, "ID", x + 24, y + 55, 20, 24, 8, DIM, "Segoe UI Semibold", 1)
            GpText(c, "Copy Channel ID", x + 48, y + 55, w - 70, 24, 10.5, TXT, "Segoe UI", 0)
            pick(x + 18, y + 55, w - 36, 24, 2)
        case 8:                                   ; Duck: Channel ID, Listen on, Test the bot
            GpRound(c, x + 10, y + 10, w - 20, 24, 5, U_FIELD, U_LINE2)
            GpText(c, "1234567890123456789", x + 18, y + 10, w - 34, 24, 9.5, U_TEXT, F_NUM, 0)
            pick(x + 10, y + 10, w - 20, 24, 1)
            GpRound(c, x + 10, y + 46, 34, 18, 9, U_ACC)
            GpDot(c, x + 35, y + 55, 6.5, "FFF6EE")
            pick(x + 10, y + 46, 34, 18, 2)
            GpRound(c, x + 56, y + 42, w - 66, 28, 6, U_SURF2, U_LINE2)
            GpText(c, Lng("Test the bot"), x + 56, y + 42, w - 66, 28, 10, U_TEXT, F_UI, 1)
            pick(x + 56, y + 42, w - 66, 28, 3)
    }
}


; The little drawing for step i, in x, y, w, h: a grey Discord-like piece with the part to click
; outlined in orange.
HookStepPic(c, i, x, y, w, h) {
    BG := "1E1F22", PANEL := "2B2D31", ITEM := "3A3C42", TXT := "DBDEE1", DIM := "949BA4"
    GpRound(c, x, y, w, h, 8, BG)
    ; the part to click: an orange outline, and a number badge when there is more than one (n = which first)
    pick := (px, py, pw, ph, n := 0) => (GpRound(c, px - 2, py - 2, pw + 4, ph + 4, 7, "", U_ACC, 2)
        , n ? (GpDot(c, px + pw + 1, py - 1, 9.5, U_ACC), GpText(c, n, px + pw - 9, py - 11, 20, 20, 10.5, U_INKD, F_UI, 1)) : 0)
    row := (px, py, pw, label, col, fill := "") => (fill != "" ? GpRound(c, px, py, pw, 24, 5, fill) : 0
        , GpText(c, label, px + 10, py, pw - 14, 24, 11, col, "Segoe UI", 0))
    switch i {
        case 1:                                   ; channel list + right-click menu
            GpText(c, "TEXT CHANNELS", x + 12, y + 8, 120, 16, 8.5, DIM, "Segoe UI Semibold", 0)
            row(x + 8, y + 26, 120, "# general", DIM)
            row(x + 8, y + 52, 120, "# duck-updates", TXT, ITEM)
            GpRound(c, x + w - 112, y + 34, 104, 56, 6, PANEL)
            row(x + w - 108, y + 38, 96, "Mute Channel", DIM)
            row(x + w - 108, y + 62, 96, "Edit Channel", TXT, ITEM)
            pick(x + w - 108, y + 62, 96, 24)
        case 2:                                   ; channel settings: the list on the left
            GpRound(c, x, y, 130, h, 8, PANEL)
            row(x + 8, y + 4, 114, "Overview", DIM)
            row(x + 8, y + 26, 114, "Permissions", DIM)
            row(x + 8, y + 48, 114, "Invites", DIM)
            row(x + 8, y + 70, 114, "Integrations", TXT, ITEM)
            pick(x + 8, y + 70, 114, 24)
        case 3:                                   ; Integrations: the Webhooks row (with its >), then New Webhook
            GpRound(c, x + 10, y + 10, w - 20, 38, 6, PANEL)
            GpText(c, Chr(0xE71B), x + 18, y + 10, 20, 38, 11, DIM, "Segoe MDL2 Assets", 1)
            GpText(c, "Webhooks", x + 44, y + 12, 120, 20, 11.5, TXT, "Segoe UI Semibold", 0)
            GpText(c, "0 webhooks", x + 44, y + 29, 120, 16, 8.5, DIM, "Segoe UI", 0)
            GpText(c, Chr(0xE76C), x + w - 36, y + 10, 18, 38, 10, DIM, "Segoe MDL2 Assets", 1)
            pick(x + 10, y + 10, w - 20, 38, 1)
            GpRound(c, x + 10, y + 62, 104, 26, 5, "7983F5")
            GpText(c, "New Webhook", x + 10, y + 62, 104, 26, 10, "FFFFFF", "Segoe UI Semibold", 1)
            pick(x + 10, y + 62, 104, 26, 2)
        case 4:                                   ; the new webhook: avatar, name
            GpRound(c, x + 10, y + 10, w - 20, h - 20, 6, PANEL)
            GpDot(c, x + 36, y + h / 2, 14, "F0B232")
            GpText(c, Chr(0xE77B), x + 22, y + h / 2 - 14, 28, 28, 13, "1E1F22", "Segoe MDL2 Assets", 1)
            GpText(c, "NAME", x + 62, y + 18, 80, 16, 8.5, DIM, "Segoe UI Semibold", 0)
            GpRound(c, x + 62, y + 36, w - 90, 26, 4, BG)
            GpText(c, "Duck", x + 70, y + 36, w - 100, 26, 11.5, TXT, "Segoe UI", 0)
            pick(x + 62, y + 36, w - 90, 26)
        case 5:                                   ; Copy Webhook URL
            GpRound(c, x + 10, y + 10, w - 20, h - 20, 6, PANEL)
            GpText(c, "Duck  ·  # duck-updates", x + 20, y + 14, w - 40, 20, 10.5, DIM, "Segoe UI", 0)
            GpRound(c, x + 20, y + 42, 128, 26, 4, "4E5058")
            GpText(c, "Copy Webhook URL", x + 20, y + 42, 128, 26, 10, "FFFFFF", "Segoe UI Semibold", 1)
            pick(x + 20, y + 42, 128, 26)
        case 6:                                   ; Duck: the Discord link box + test button
            GpRound(c, x + 10, y + 12, w - 20, 26, 6, U_FIELD, U_LINE2)
            GpText(c, "https://discord.com/api/webhooks/…", x + 18, y + 12, w - 34, 26, 9.5, U_BODY, "Segoe UI", 0)
            pick(x + 10, y + 12, w - 20, 26, 1)
            GpRound(c, x + 10, y + 50, w - 20, 30, 6, U_SURF2, U_LINE2)
            pick(x + 10, y + 50, w - 20, 30, 2)
            GpText(c, Chr(0xE724), x + 18, y + 50, 20, 30, 10, U_BODY, "Segoe MDL2 Assets", 1)
            GpText(c, Lng("Send a test message"), x + 42, y + 50, w - 60, 30, 11, U_TEXT, F_UI, 0)
    }
}

HookHelpClose(*) {
    SetTimer(HBHoverTick, 0)
    try HB.gui.Destroy()
    HB.gui := "", HB.btn := Map(), HB.hover := 0, HB.down := 0
}

HBMouseDown(wParam, lParam, msg, hwnd) {
    if !HB.btn.Has(hwnd)
        return
    HB.down := hwnd, HB.hover := hwnd, UI.down := hwnd
    UISetPic(HB.btn[hwnd].ctrl, UIDrawCtl(HB.btn[hwnd], true))
    DllCall("UpdateWindow", "Ptr", hwnd)
}

HBMouseUp(*) {
    if !HB.down
        return
    was := HB.down
    HB.down := 0
    if (UI.down = was)
        UI.down := 0
    if HB.btn.Has(was)
        UISetPic(HB.btn[was].ctrl, UIDrawCtl(HB.btn[was], HB.hover = was))
}

HBHoverTick() {
    if !HB.gui
        return SetTimer(HBHoverTick, 0)
    if (HB.down && !GetKeyState("LButton", "P"))
        HBMouseUp()
    MouseGetPos(, , &win, &ctl, 2)
    h := (win = HB.gui.Hwnd && ctl != "" && HB.btn.Has(ctl)) ? ctl : 0
    if (h = HB.hover)
        return
    old := HB.hover
    HB.hover := h
    if (old && HB.btn.Has(old))
        UISetPic(HB.btn[old].ctrl, UIDrawCtl(HB.btn[old], false))
    if h
        UISetPic(HB.btn[h].ctrl, UIDrawCtl(HB.btn[h], true))
}
