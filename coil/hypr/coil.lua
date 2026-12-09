-- Coil integration for Hyprland (Lua config).
-- Loaded from ~/.config/hypr/hyprland.lua with:   require("coil")
-- Startup lives in hyprland.lua's hyprland.start block (`coild start`).
-- Every bind falls back to something sane when Coil isn't running.
--
-- Descriptions use "Category: text" — Coil's keybind cheat sheet
-- (SUPER + /) groups binds by that category.

local home = os.getenv("HOME") or ""
local coild = home .. "/.local/bin/coild"
local qs = "quickshell -c coil ipc call "

local function ipc(args, fallback)
    local cmd = qs .. args .. " 2>/dev/null"
    if fallback then cmd = cmd .. " || " .. fallback end
    return hl.dsp.exec_cmd(cmd)
end

local function d(text) return { description = "Coil: " .. text } end

local mod = "SUPER"
hl.bind(mod .. " + R",         ipc("panel toggle launcher", "wofi --show drun"), d("App launcher"))
hl.bind(mod .. " + SPACE",     ipc("panel toggle launcher", "wofi --show drun"), d("App launcher"))
hl.bind(mod .. " + A",         ipc("panel toggle hub"),                          d("Control hub"))
hl.bind(mod .. " + O",         ipc("panel toggle services"),                     d("OpenRC services"))
hl.bind(mod .. " + G",         ipc("panel toggle games"),                        d("Game launcher"))
hl.bind(mod .. " + T",         ipc("panel toggle trading"),                      d("Trading bot dashboard"))
hl.bind(mod .. " + D",         ipc("panel toggle downloads"),                    d("Downloads (sorter, undo, clean up)"))
hl.bind(mod .. " + B",         ipc("panel toggle manga"),                        d("Manga (library, MangaDex, reader)"))
hl.bind(mod .. " + Y",         hl.dsp.exec_cmd(home .. "/.local/bin/coil-voice listen"), d("Voice command (say it, then wait)"))
hl.bind(mod .. " + SHIFT + Y", hl.dsp.exec_cmd(home .. "/.local/bin/coil-voice wake toggle"), d("Voice: \"hey coil\" wake word on/off"))
hl.bind(mod .. " + SHIFT + T", hl.dsp.exec_cmd(home .. "/.local/bin/coil-screen translate"), d("Screen: translate a selection"))
hl.bind(mod .. " + SHIFT + O", hl.dsp.exec_cmd(home .. "/.local/bin/coil-screen grab"),      d("Screen: copy the text in a selection"))
hl.bind(mod .. " + SHIFT + E", hl.dsp.exec_cmd(home .. "/.local/bin/coil-screen explain"),   d("Screen: Claude explains a selection"))
hl.bind(mod .. " + SHIFT + P", hl.dsp.exec_cmd(home .. "/.local/bin/coil-screen color"),     d("Screen: colour picker + palette"))
hl.bind(mod .. " + SHIFT + H", ipc("overlay toggle"),                             d("Game overlay on/off (temps, load, Discord, song)"))
hl.bind(mod .. " + ALT + W",   ipc("panel toggle radar"),                        d("Rain radar + rain in the next 3 hours"))
hl.bind(mod .. " + SHIFT + G", ipc("panel toggle deals"),                        d("Steam deals worth buying"))
hl.bind(mod .. " + K",         ipc("panel toggle usage"),                        d("Screen time (apps today / this week)"))
hl.bind(mod .. " + X",         ipc("panel toggle chat"),                         d("Chat with coil (type commands, undo, reminders, routines)"))
hl.bind(mod .. " + U",         ipc("briefing open"),                             d("Daily briefing (weather, school, bot, manga)"))
hl.bind(mod .. " + I",         ipc("panel toggle settings"),                     d("Settings (look, effects, system)"))
local function wd(text) return { description = "Wallpaper: " .. text } end
hl.bind(mod .. " + W",         ipc("panel toggle walls"), wd("Open wallpaper switcher"))
hl.bind(mod .. " + SHIFT + W", ipc("wallpaper random"),   wd("Random wallpaper"))
hl.bind(mod .. " + ALT + RIGHT", ipc("wallpaper next"),   wd("Next wallpaper"))
hl.bind(mod .. " + ALT + LEFT",  ipc("wallpaper prev"),   wd("Previous wallpaper"))
hl.bind(mod .. " + ALT + R",   ipc("record toggle"),                             d("Record screen → MP4 + GIF (again to stop)"))
hl.bind(mod .. " + SHIFT + V", ipc("panel toggle clips"),                        d("Clipboard history"))
hl.bind(mod .. " + TAB",       ipc("panel toggle peek"),                         d("Window peek (all windows)"))
hl.bind(mod .. " + ESCAPE",    ipc("panel toggle power"),                        d("Power menu"))
hl.bind(mod .. " + SLASH",     ipc("panel toggle keys"),                         d("Keybind cheat sheet"))
hl.bind(mod .. " + F1",        ipc("panel toggle keys"),                         d("Keybind cheat sheet"))
hl.bind(mod .. " + N",         ipc("nightlight toggle"),                         d("Toggle night light"))
hl.bind(mod .. " + SHIFT + N", ipc("notifs clear"),                              d("Clear notifications"))
hl.bind(mod .. " + SHIFT + R", hl.dsp.exec_cmd(coild .. " env && " .. coild .. " restart"), d("Restart shell"))

-- Volume keys stay in hyprland.lua (wpctl); Coil's OSD reacts to any
-- PipeWire volume change, so it shows up anyway.

-- blur the shell's floating layers
hl.layer_rule({
    name  = "coil-blur",
    match = { namespace = "^coil-(bar|notifications|osd)$" },
    blur  = true,
    ignore_alpha = 0.3,
})
hl.layer_rule({
    name  = "coil-no-anim-wallpaper",
    match = { namespace = "^coil-wallpaper$" },
    no_anim = true,
})

-- music windows: spinning disk (double-click it for the EQ), lyrics
local function md(text) return { description = "Music: " .. text } end
hl.bind(mod .. " + ALT + D", ipc("music toggle disk"),   md("Spinning disk"))
hl.bind(mod .. " + ALT + L", ipc("music toggle lyrics"), md("Lyrics"))
hl.bind(mod .. " + ALT + T", ipc("fx toggle songColors"), md("Theme follows the song cover (toggle)"))
hl.bind(mod .. " + ALT + G", ipc("fx toggle visualizer"), md("Wallpaper visualizer (toggle)"))
hl.bind(mod .. " + ALT + P", ipc("fx toggle pulse"),      md("Borders pulse with the beat (toggle)"))
hl.bind(mod .. " + ALT + Y", ipc("fx toggle lyrics"),     md("Lyrics on the desktop (toggle)"))
hl.bind(mod .. " + ALT + N", ipc("music toggle card"),    md("Now-playing card (saved + copied)"))

-- lock screen with the spinning disc + lyrics (falls back to hyprlock)
hl.bind(mod .. " + L", ipc("lock lock", "hyprlock"), d("Lock screen"))
-- if the shell dies while locked, let hyprlock take over the lock
hl.config({ misc = { allow_session_lock_restore = true } })
hl.window_rule({
    name  = "coil-music-float",
    match = { class = "^org\\.quickshell$", title = "^Coil (Disk|EQ|Lyrics)$" },
    float = true,
    opaque = true,
})
hl.window_rule({
    name  = "coil-music-disk",
    match = { class = "^org\\.quickshell$", title = "^Coil Disk$" },
    size  = "360 430",
    move  = "monitor_w*0.5-700 monitor_h*0.5-215",
    border_size = 0,
    no_shadow   = true,
    no_blur     = true,
    pin         = true,         -- stays on every workspace
})
hl.window_rule({
    name  = "coil-music-eq",
    match = { class = "^org\\.quickshell$", title = "^Coil EQ$" },
    size  = "500 470",
    move  = "monitor_w*0.5-320 monitor_h*0.5-235",
    border_size = 0,
})
hl.window_rule({
    name  = "coil-music-card",
    match = { class = "^org\\.quickshell$", title = "^Coil Card$" },
    float = true,
    size  = "540 675",
    move  = "monitor_w*0.5-270 monitor_h*0.5-337",
    border_size = 0,
    no_shadow   = true,
    pin         = true,
})
hl.window_rule({
    name  = "coil-music-lyrics",
    match = { class = "^org\\.quickshell$", title = "^Coil Lyrics$" },
    size  = "440 600",
    move  = "monitor_w*0.5+200 monitor_h*0.5-300",
    border_size = 0,
})

-- windows pop in with a little overshoot (Coil flashes the accent border
-- on open, Fx.flash) and sink away on close
hl.curve("coilPop",  { type = "bezier", points = { {0.34, 1.56}, {0.64, 1} } })
hl.curve("coilSink", { type = "bezier", points = { {0.55, 0}, {1, 0.45} } })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 3.6, bezier = "coilPop",  style = "popin 70%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.4, bezier = "coilSink", style = "popin 80%" })
hl.animation({ leaf = "border",     enabled = true, speed = 2.5, bezier = "easeOutQuint" })

-- window border colours follow the wallpaper (written by bin/coil-theme)
local state = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
pcall(dofile, state .. "/coil/hypr-colors.lua")
